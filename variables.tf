# Only the inputs this layer sets are exposed here. Everything else uses the defaults in
# modules/postgresql/variables.tf (storage tier, auto-grow, maintenance window, admin login, ...).
# Inputs left unset (null) fall back to the module defaults.

maintenance_window = { day_of_week = 0, start_hour = 2, start_minute = 0 }
# ── Remote state ─────────────────────────────────────────────────────────────

variable "tfe_organization" {
  type = string
}

variable "shared_workspace" {
  description = "TFE workspace name of the 200-shared layer"
  type        = string
}

# ── Placement ────────────────────────────────────────────────────────────────

variable "resource_group_name" {
  description = "Existing resource group for the server and its private endpoint"
  type        = string
}

variable "server_name" {
  description = "Globally unique server name"
  type        = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

# ── Existing network (created by hand by the network team) ──────────────────

variable "network_resource_group_name" {
  type = string
}

variable "vnet_name" {
  type = string
}

variable "private_endpoint_subnet_name" {
  description = "Existing subnet for the server's private endpoint"
  type        = string
}

variable "private_dns_zone_id" {
  description = "Central privatelink.postgres.database.azure.com zone in the hub"
  type        = string
}

# ── Server ───────────────────────────────────────────────────────────────────

variable "postgres_version" {
  type    = string
  default = null
}

variable "sku_name" {
  type    = string
  default = null
}

variable "storage_mb" {
  type    = number
  default = null
}

variable "high_availability_mode" {
  description = "ZoneRedundant | SameZone | null (no standby)"
  type        = string
  default     = "ZoneRedundant"
}

variable "zone" {
  type    = string
  default = null
}

variable "standby_availability_zone" {
  type    = string
  default = null
}

variable "maintenance_window" {
  description = "Custom window (UTC), { day_of_week = 0-6 (0 = Sunday), start_hour, start_minute }. null = system-managed."
  type = object({
    day_of_week  = number
    start_hour   = number
    start_minute = number
  })
  default = null
}

variable "backup_retention_days" {
  type    = number
  default = null
}

variable "geo_redundant_backup_enabled" {
  description = "Set at creation only. Changing it recreates the server."
  type        = bool
  default     = null
}

# ── Authentication ───────────────────────────────────────────────────────────

variable "entra_auth_enabled" {
  type    = bool
  default = null
}

variable "entra_administrators" {
  description = "principal name => { object_id, principal_type }"
  type = map(object({
    object_id      = string
    principal_type = string
  }))
  default = {}
}

variable "password_auth_enabled" {
  type    = bool
  default = null
}

variable "administrator_password_version" {
  description = "Increase this to rotate the admin password"
  type        = number
  default     = null
}

# ── Databases & parameters ───────────────────────────────────────────────────

variable "pgbouncer_enabled" {
  type    = bool
  default = null
}

variable "databases" {
  type = map(object({
    charset   = optional(string)
    collation = optional(string)
  }))
  default = {}
}

variable "server_configurations" {
  type    = map(string)
  default = {}
}

# ── Subscription ─────────────────────────────────────────────────────────────

variable "resource_providers_to_register" {
  description = "Resource provider namespaces this layer needs (PostgreSQL, private endpoints, diagnostics)"
  type        = list(string)
  default = [
    "Microsoft.DBforPostgreSQL",
    "Microsoft.Network",
    "Microsoft.Insights",
  ]
}
