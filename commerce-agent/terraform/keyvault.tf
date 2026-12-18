data "azurerm_client_config" "current" {}

# Key Vault names are global across Azure: add a random suffix.
resource "random_string" "kv_suffix" {
  length  = 6
  special = false
  upper   = false
}

# The vault is created empty. Secrets are set by hand with scripts/set-secrets.ps1,
# so their values never appear in Git or in the Terraform state.
resource "azurerm_key_vault" "main" {
  name                = "kv-cagent-${random_string.kv_suffix.result}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"
  tags                = var.tags

  rbac_authorization_enabled = true
  soft_delete_retention_days = 7
  purge_protection_enabled   = false
}

# Me: create and change secrets.
resource "azurerm_role_assignment" "kv_secrets_officer_me" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = var.admin_object_id
}

# The VM (External Secrets Operator): read secrets only.
resource "azurerm_role_assignment" "kv_secrets_user_vm" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.vm.principal_id
}
