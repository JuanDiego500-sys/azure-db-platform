variable "project_name" {
  description = "Short name used as a prefix for all resource names."
  type        = string
  default     = "azure-db-platform"
}

variable "location" {
  description = "Azure region where resources will be created."
  type        = string
  # Azure for Students only allows: brazilsouth, westus, spaincentral,
  # francecentral, northcentralus (policy "Allowed resource deployment regions").
  default = "northcentralus"
}

variable "tags" {
  description = "Tags to apply to all resources."
  type        = map(string)
  default = {
    project    = "azure-db-platform"
    managed_by = "terraform"
  }
}

variable "allowed_ssh_cidr" {
  description = "Your public IP in CIDR notation (e.g. 203.0.113.10/32). Only this address can SSH to the VM."
  type        = string
}
# VM size history:
# - Free Trial (eastus): B2s unavailable (SkuNotAvailable) -> D2als_v7.
# - Azure for Students (northcentralus): D2als_v7 family quota is 0
#   (OperationNotAllowed ... StandardDalsv7Family Cores quota) -> B2als_v2.
#   Check quotas with: az vm list-usage -l <region> -o table
variable "vm_size" {
  description = "Azure VM size. B2als_v2 = 2 vCPU (AMD, burstable) / 4 GB RAM, cheaper than D2als_v7."
  type        = string
  default     = "Standard_B2als_v2"
}

variable "admin_username" {
  description = "Linux admin user for SSH."
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key" {
  description = "SSH public key content (ssh-ed25519 AAAA...) allowed to log in to the VM."
  type        = string
}

variable "auto_shutdown_time" {
  description = "Daily time (HHmm, 24h) when the VM is shut down and deallocated."
  type        = string
  default     = "2300"
}

variable "auto_shutdown_timezone" {
  description = "Windows timezone ID for the shutdown schedule (e.g. 'SA Pacific Standard Time' = Bogotá, UTC-5)."
  type        = string
  default     = "SA Pacific Standard Time"
}

variable "admin_object_id" {
  description = "Entra ID object ID of the human admin who gets 'Key Vault Secrets Officer' on the vault."
  type        = string
}

variable "k3s_version" {
  description = "k3s version installed by cloud-init (see github.com/k3s-io/k3s/releases)."
  type        = string
  default     = "v1.36.6+k3s1"
}

variable "k9s_version" {
  description = "k9s version installed by cloud-init (see github.com/derailed/k9s/releases)."
  type        = string
  default     = "v0.51.0"
}