output "id" {
  value = azurerm_postgresql_flexible_server.this.id
}

output "name" {
  value = azurerm_postgresql_flexible_server.this.name
}

output "fqdn" {
  description = "Resolves to the private endpoint IP through the privatelink zone"
  value       = azurerm_postgresql_flexible_server.this.fqdn
}

output "pgbouncer_port" {
  description = "Connect here for pooled connections (same FQDN). Direct connections use 5432."
  value       = var.pgbouncer_enabled ? 6432 : null
}

output "administrator_login" {
  value = var.password_auth_enabled ? var.administrator_login : null
}

output "administrator_password_secret_id" {
  description = "Versionless Key Vault secret ID holding the admin password (null without password auth)"
  value       = try(azurerm_key_vault_secret.admin_password[0].versionless_id, null)
}

output "administrator_password_secret_name" {
  value = try(azurerm_key_vault_secret.admin_password[0].name, null)
}

output "databases" {
  value = keys(azurerm_postgresql_flexible_server_database.this)
}

output "private_endpoint_ip" {
  value = azurerm_private_endpoint.this.private_service_connection[0].private_ip_address
}
