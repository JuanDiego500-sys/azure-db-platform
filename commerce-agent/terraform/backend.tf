# Same storage account as the platform, but a DIFFERENT state file (key).
# Two state files = two independent stacks: destroying one never touches the other.
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-tfstate"
    storage_account_name = "sttfstate97nlwj"
    container_name       = "tfstate"
    key                  = "commerce-agent.tfstate"
    use_azuread_auth     = true
  }
}
