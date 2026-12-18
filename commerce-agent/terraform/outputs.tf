output "resource_group_name" {
  description = "Resource group that contains all commerce-agent resources."
  value       = azurerm_resource_group.main.name
}

output "vm_public_ip" {
  description = "Public IP address of the VM."
  value       = azurerm_public_ip.vm.ip_address
}

output "ssh_command" {
  description = "Command to connect to the VM."
  value       = "ssh -i ~/.ssh/id_ed25519_azure ${var.admin_username}@${azurerm_public_ip.vm.ip_address}"
}

output "key_vault_name" {
  description = "Name of the Key Vault (used by scripts/set-secrets.ps1)."
  value       = azurerm_key_vault.main.name
}

output "key_vault_uri" {
  description = "Goes into k8s/secret-store/cluster-secret-store.yaml (vaultUrl)."
  value       = azurerm_key_vault.main.vault_uri
}
