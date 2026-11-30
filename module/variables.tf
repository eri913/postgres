# Inputs that have a default are `nullable = false` (except where null means "off"): passing null
# falls back to the default here, so callers can pass every input through without repeating defaults.

# ── Placement ────────────────────────────────────────────────────────────────

variable "name" {
  description = "Server name — globally unique (becomes <name>.postgres.database.azure.com), 3-63 chars, lowercase letters, digits and hyphens"
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.name))
    error_message = "name must be 3-63 chars of lowercase letters, digits and hyphens, and not start or end with a hyphen."
  }
}

variable "resource_group_name" {
  description = "Existing resource group for the server and its private endpoint"
  type        = string
}

variable "location" {
  type = string
}

variable "tags" {
  type     = map(string)
  default  = {}
  nullable = false
}

# ── Server ───────────────────────────────────────────────────────────────────

variable "postgres_version" {
  description = "Major version. Upgrading in place is supported. Downgrading is not."
  type        = string
  default     = "17"
  nullable    = false
}

variable "sku_name" {
  description = "<tier>_<vm size>. HA needs General Purpose (GP_) or Memory Optimized (MO_). Burstable (B_) is not supported."
  type        = string
  default     = "GP_Standard_D4ds_v5"
  nullable    = false
}

variable "storage_mb" {
  description = "Allocated storage. Only fixed Premium SSD sizes are allowed (32 GiB, 64 GiB, 128 GiB, ...). It can grow but never shrink."
  type        = number
  default     = 131072
  nullable    = false

  validation {
    condition     = contains([32768, 65536, 131072, 262144, 524288, 1048576, 2097152, 4193280, 4194304, 8388608, 16777216, 33553408], var.storage_mb)
    error_message = "storage_mb must be a Flexible Server disk size: 32768, 65536, 131072, 262144, 524288, 1048576, 2097152, 4193280, 4194304, 8388608, 16777216 or 33553408."
  }
}

variable "storage_tier" {
  description = "Premium SSD performance tier (P10, P15, P20, ...). null = the default for storage_mb."
  type        = string
  default     = null
}

variable "auto_grow_enabled" {
  description = "Grow storage automatically before it fills up"
  type        = bool
  default     = true
  nullable    = false
}

# ── High availability ────────────────────────────────────────────────────────

variable "high_availability_mode" {
  description = "ZoneRedundant = standby in another zone (recommended). SameZone = standby in the primary's zone. null = no standby."
  type        = string
  default     = "ZoneRedundant"

  validation {
    condition     = var.high_availability_mode == null || contains(["ZoneRedundant", "SameZone"], coalesce(var.high_availability_mode, "-"))
    error_message = "high_availability_mode must be ZoneRedundant, SameZone or null."
  }
}

variable "zone" {
  description = "Availability zone of the primary. Only used at creation. Failovers swap primary and standby, and Terraform ignores that."
  type        = string
  default     = "1"
  nullable    = false
}

variable "standby_availability_zone" {
  description = "Availability zone of the standby (ZoneRedundant only). It must differ from zone."
  type        = string
  default     = "2"
  nullable    = false
}

variable "maintenance_window" {
  description = "Custom weekly patching window (UTC). day_of_week: 0 = Sunday. null = system-managed window. With HA, the standby is patched first, so the outage is about one failover."
  type = object({
    day_of_week  = number
    start_hour   = number
    start_minute = number
  })
  default = null
}

# ── Backup ───────────────────────────────────────────────────────────────────

variable "backup_retention_days" {
  description = "Point-in-time restore window, 7-35 days"
  type        = number
  default     = 35
  nullable    = false

  validation {
    condition     = var.backup_retention_days >= 7 && var.backup_retention_days <= 35
    error_message = "backup_retention_days must be between 7 and 35."
  }
}

variable "geo_redundant_backup_enabled" {
  description = "Copy backups to the paired region. Can only be set at creation. Changing it recreates the server."
  type        = bool
  default     = false
  nullable    = false
}

# ── Network (private endpoint only, no public access) ────────────────────────

variable "private_endpoint_subnet_id" {
  description = "Existing subnet for the server's private endpoint"
  type        = string
}

variable "private_dns_zone_id" {
  description = "Central privatelink.postgres.database.azure.com zone in the hub"
  type        = string
}

# ── Authentication ───────────────────────────────────────────────────────────

variable "entra_auth_enabled" {
  description = "Allow Entra ID logins (tokens, Workload Identity). Admins come from entra_administrators."
  type        = bool
  default     = true
  nullable    = false
}

variable "entra_administrators" {
  description = "Entra ID admins, keyed by principal name (group display name, UPN or SP display name). principal_type: Group | User | ServicePrincipal. object_id is the Entra object ID."
  type = map(object({
    object_id      = string
    principal_type = string
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for a in values(var.entra_administrators) : contains(["Group", "User", "ServicePrincipal"], a.principal_type)])
    error_message = "principal_type must be Group, User or ServicePrincipal."
  }
}

variable "password_auth_enabled" {
  description = "Allow password logins. true creates a local admin whose password goes to Key Vault only, never to state."
  type        = bool
  default     = true
  nullable    = false
}

variable "administrator_login" {
  description = "Local admin user name (password_auth_enabled only). Can't be changed after creation."
  type        = string
  default     = "pgadmin"
  nullable    = false
}

variable "administrator_password_version" {
  description = "Increase this to rotate the local admin password. The server and the Key Vault secret are updated in the same apply."
  type        = number
  default     = 1
  nullable    = false
}

variable "key_vault_id" {
  description = "Key Vault that receives the admin password. Required when password_auth_enabled. The Terraform identity needs Key Vault Secrets Officer on it and network access to it."
  type        = string
  default     = null
}

variable "administrator_password_secret_name" {
  description = "Key Vault secret name for the admin password. null = <name>-admin-password."
  type        = string
  default     = null
}

# ── Databases & parameters ───────────────────────────────────────────────────

variable "scram_only" {
  description = "With password auth: accept only SCRAM-SHA-256 and reject MD5 logins. Hash new passwords as SCRAM."
  type        = bool
  default     = true
  nullable    = false
}

variable "databases" {
  description = "Databases to create, keyed by name"
  type = map(object({
    charset   = optional(string, "UTF8")
    collation = optional(string, "en_US.utf8")
  }))
  default  = {}
  nullable = false
}

variable "pgbouncer_enabled" {
  description = "Built-in PgBouncer on port 6432 (same host name). It isn't available on Burstable SKUs. After an HA failover it restarts on the new primary."
  type        = bool
  default     = true
  nullable    = false
}

variable "server_configurations" {
  description = "Server parameters, e.g. { \"azure.extensions\" = \"PGCRYPTO\" }. They are merged over the module baseline (TLS 1.2+, SCRAM, PgBouncer), so an entry here wins."
  type        = map(string)
  default     = {}
  nullable    = false
}

# ── Monitoring ───────────────────────────────────────────────────────────────

variable "log_analytics_workspace_id" {
  description = "Send server logs and metrics here. null = no diagnostic setting."
  type        = string
  default     = null
}
