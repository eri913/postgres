data "azurerm_client_config" "current" {}

locals {
  password_secret_name = coalesce(var.administrator_password_secret_name, "${var.name}-admin-password")

  # Security and pooling baseline. var.server_configurations is merged on top, so callers can override it.
  baseline_configurations = merge(
    {
      "require_secure_transport" = "on"
      "ssl_min_protocol_version" = "TLSv1.2"
      "pgbouncer.enabled"        = tostring(var.pgbouncer_enabled)
    },
    var.password_auth_enabled && var.scram_only ? {
      "password_encryption"                 = "scram-sha-256"
      "azure.accepted_password_auth_method" = "scram-sha-256"
    } : {},
  )

  server_configurations = merge(local.baseline_configurations, var.server_configurations)
}

# ── Local admin password ─────────────────────────────────────────────────────
# Ephemeral + write-only: the password is generated during apply and sent to the server and to
# Key Vault. It is never stored in state or plan. It is only sent again when
# administrator_password_version changes, and then the server and the secret get the same new value.

ephemeral "random_password" "admin" {
  count = var.password_auth_enabled ? 1 : 0

  length           = 32
  special          = true
  override_special = "!#%*()-_=+[]{}<>:?" # no characters that need escaping in connection strings
  min_lower        = 2
  min_upper        = 2
  min_numeric      = 2
  min_special      = 2
}

# ── Server ───────────────────────────────────────────────────────────────────

resource "azurerm_postgresql_flexible_server" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  version             = var.postgres_version
  sku_name            = var.sku_name
  zone                = var.zone
  tags                = var.tags

  storage_mb        = var.storage_mb
  storage_tier      = var.storage_tier
  auto_grow_enabled = var.auto_grow_enabled

  backup_retention_days        = var.backup_retention_days
  geo_redundant_backup_enabled = var.geo_redundant_backup_enabled

  # Private endpoint only (deny-public policy). No VNet injection, so no delegated subnet.
  public_network_access_enabled = false

  authentication {
    active_directory_auth_enabled = var.entra_auth_enabled
    password_auth_enabled         = var.password_auth_enabled
    tenant_id                     = var.entra_auth_enabled ? data.azurerm_client_config.current.tenant_id : null
  }

  administrator_login               = var.password_auth_enabled ? var.administrator_login : null
  administrator_password_wo         = var.password_auth_enabled ? ephemeral.random_password.admin[0].result : null
  administrator_password_wo_version = var.password_auth_enabled ? var.administrator_password_version : null

  dynamic "high_availability" {
    for_each = var.high_availability_mode == null ? [] : [var.high_availability_mode]
    content {
      mode                      = high_availability.value
      standby_availability_zone = high_availability.value == "ZoneRedundant" ? var.standby_availability_zone : null
    }
  }

  # No block = system-managed window
  dynamic "maintenance_window" {
    for_each = var.maintenance_window == null ? [] : [var.maintenance_window]
    content {
      day_of_week  = maintenance_window.value.day_of_week
      start_hour   = maintenance_window.value.start_hour
      start_minute = maintenance_window.value.start_minute
    }
  }

  lifecycle {
    # A failover swaps primary and standby zones. Without this, the next plan would try to swap them back.
    ignore_changes = [
      zone,
      high_availability[0].standby_availability_zone,
    ]

    precondition {
      condition     = var.high_availability_mode == null || !startswith(var.sku_name, "B_")
      error_message = "High availability is not supported on Burstable (B_) SKUs. Use GP_ or MO_."
    }
    precondition {
      condition     = var.high_availability_mode != "ZoneRedundant" || var.zone != var.standby_availability_zone
      error_message = "ZoneRedundant HA needs standby_availability_zone to differ from zone."
    }
    precondition {
      condition     = !var.password_auth_enabled || var.key_vault_id != null
      error_message = "password_auth_enabled = true needs key_vault_id, or the generated admin password would be lost."
    }
    precondition {
      condition     = var.password_auth_enabled || (var.entra_auth_enabled && length(var.entra_administrators) > 0)
      error_message = "Enable password auth, or enable Entra auth with at least one entry in entra_administrators. Otherwise nobody can log in."
    }
    precondition {
      condition     = var.entra_auth_enabled || length(var.entra_administrators) == 0
      error_message = "entra_administrators is set but entra_auth_enabled is false."
    }
    precondition {
      condition     = !var.pgbouncer_enabled || !startswith(var.sku_name, "B_")
      error_message = "Built-in PgBouncer is not supported on Burstable (B_) SKUs."
    }
  }
}

resource "azurerm_key_vault_secret" "admin_password" {
  count = var.password_auth_enabled ? 1 : 0

  name             = local.password_secret_name
  key_vault_id     = var.key_vault_id
  value_wo         = ephemeral.random_password.admin[0].result
  value_wo_version = var.administrator_password_version
  content_type     = "PostgreSQL admin password for ${var.administrator_login}@${azurerm_postgresql_flexible_server.this.fqdn}"
  tags             = var.tags
}

# ── Entra ID administrators ──────────────────────────────────────────────────

resource "azurerm_postgresql_flexible_server_active_directory_administrator" "this" {
  for_each = var.entra_administrators

  server_name         = azurerm_postgresql_flexible_server.this.name
  resource_group_name = var.resource_group_name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  object_id           = each.value.object_id
  principal_name      = each.key
  principal_type      = each.value.principal_type
}

# ── Private endpoint ─────────────────────────────────────────────────────────

resource "azurerm_private_endpoint" "this" {
  name                = "pe-${azurerm_postgresql_flexible_server.this.name}"
  location            = var.location
  resource_group_name = var.resource_group_name
  subnet_id           = var.private_endpoint_subnet_id
  tags                = var.tags

  private_service_connection {
    name                           = "psc-${azurerm_postgresql_flexible_server.this.name}"
    private_connection_resource_id = azurerm_postgresql_flexible_server.this.id
    subresource_names              = ["postgresqlServer"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "postgresql"
    private_dns_zone_ids = [var.private_dns_zone_id]
  }
}

# ── Databases & parameters ───────────────────────────────────────────────────

resource "azurerm_postgresql_flexible_server_database" "this" {
  for_each = var.databases

  name      = each.key
  server_id = azurerm_postgresql_flexible_server.this.id
  charset   = each.value.charset
  collation = each.value.collation

  lifecycle {
    prevent_destroy = true # removing a map entry would drop the database
  }
}

# Static parameters (e.g. shared_preload_libraries) only take effect after a server restart.
resource "azurerm_postgresql_flexible_server_configuration" "this" {
  for_each = local.server_configurations

  name      = each.key
  server_id = azurerm_postgresql_flexible_server.this.id
  value     = each.value
}

# ── Diagnostics ──────────────────────────────────────────────────────────────

resource "azurerm_monitor_diagnostic_setting" "this" {
  count = var.log_analytics_workspace_id == null ? 0 : 1

  name                       = "diag-${azurerm_postgresql_flexible_server.this.name}"
  target_resource_id         = azurerm_postgresql_flexible_server.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category_group = "allLogs"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
