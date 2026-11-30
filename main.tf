module "postgresql" {
  source = "../modules/postgresql"

  name                = var.server_name
  resource_group_name = data.azurerm_resource_group.database.name
  location            = data.azurerm_resource_group.database.location
  tags                = var.tags

  postgres_version = var.postgres_version
  sku_name         = var.sku_name
  storage_mb       = var.storage_mb

  high_availability_mode    = var.high_availability_mode
  zone                      = var.zone
  standby_availability_zone = var.standby_availability_zone

  maintenance_window = var.maintenance_window

  backup_retention_days        = var.backup_retention_days
  geo_redundant_backup_enabled = var.geo_redundant_backup_enabled

  private_endpoint_subnet_id = data.azurerm_subnet.private_endpoints.id
  private_dns_zone_id        = var.private_dns_zone_id

  entra_auth_enabled             = var.entra_auth_enabled
  entra_administrators           = var.entra_administrators
  password_auth_enabled          = var.password_auth_enabled
  administrator_password_version = var.administrator_password_version
  key_vault_id                   = local.shared.key_vault_id

  pgbouncer_enabled     = var.pgbouncer_enabled
  databases             = var.databases
  server_configurations = var.server_configurations

  log_analytics_workspace_id = local.shared.log_analytics_workspace_id
}
