output "server_id" {
  value = module.postgresql.id
}

output "fqdn" {
  value = module.postgresql.fqdn
}

output "pgbouncer_port" {
  value = module.postgresql.pgbouncer_port
}

output "administrator_login" {
  value = module.postgresql.administrator_login
}

output "administrator_password_secret_name" {
  description = "Key Vault secret (200-shared vault) that holds the admin password — read it with ESO or az keyvault secret show"
  value       = module.postgresql.administrator_password_secret_name
}

output "databases" {
  value = module.postgresql.databases
}

output "private_endpoint_ip" {
  value = module.postgresql.private_endpoint_ip
}
