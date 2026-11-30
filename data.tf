# Pre-created by the platform/landing-zone team
data "azurerm_resource_group" "database" {
  name = var.resource_group_name
}

# Created by hand by the network team — looked up directly, not via remote state
data "azurerm_subnet" "private_endpoints" {
  name                 = var.private_endpoint_subnet_name
  virtual_network_name = var.vnet_name
  resource_group_name  = var.network_resource_group_name
}

# Key Vault (admin password) and Log Analytics (diagnostics)
data "terraform_remote_state" "shared" {
  backend = "remote"
  config = {
    organization = var.tfe_organization
    workspaces = {
      name = var.shared_workspace
    }
  }
}

locals {
  shared = data.terraform_remote_state.shared.outputs
}
