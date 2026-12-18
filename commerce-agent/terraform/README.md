# terraform

Azure infrastructure for commerce-agent. Same layout as the platform's [`terraform/`](../../terraform/).

## What it creates

- Resource group `rg-commerce-agent`, VNet `10.1.0.0/16`, subnet, NSG (SSH only from my IP)
- Linux VM `Standard_B2as_v2` (2 vCPU / **8 GB**), Ubuntu 24.04, daily auto-shutdown at 23:00.
  cloud-init (`cloud-init.yaml.tftpl`) installs k3s and k9s on the first boot.
- User-assigned managed identity for the VM, with *Key Vault Secrets User* on the vault
- Key Vault `kv-cagent-<random>` (RBAC); my user gets *Key Vault Secrets Officer*

## State

Same storage account as the platform (`rg-tfstate` / `sttfstate97nlwj` / `tfstate`), different blob:
**`commerce-agent.tfstate`**. Two state files = two independent stacks.

## Usage

```powershell
$env:ARM_SUBSCRIPTION_ID = (az account show --query id -o tsv)
cd commerce-agent/terraform
terraform init
terraform plan
```

In normal use, GitHub Actions runs it (`.github/workflows/commerce-agent-terraform.yml`):
plan on PRs, apply after the merge. Variables come from the same GitHub secrets as the platform.
Locally, copy `terraform.tfvars.example` to `terraform.tfvars` (git-ignored).
