# Setup guide

From an empty Azure subscription to PostgreSQL + pgvector running on k3s, deployed by Argo CD.
Commands are for **Windows PowerShell** on your PC unless marked **(VM)**.

## 0. Requirements

- Azure subscription where you are **Owner** (tested with *Azure for Students*)
- Azure CLI, Terraform, Git, an SSH client
- A fork or copy of this repository on GitHub

```powershell
az login --tenant <tenant-id>
az account show --query name -o tsv     # check you are on the right subscription
```

> **Windows login error "Device information is missing"**: the CLI's Windows broker (WAM) failed.
> Use the browser login instead: `az config set core.enable_broker_on_windows=false`, then `az login` again.

## 1. Check what the subscription allows

New or student subscriptions often have restrictions. Check them **before** writing Terraform.

```powershell
# Allowed regions (Azure Policy)
az policy assignment list --query "[].{name:displayName, params:parameters}" -o json

# vCPU quota per VM family in a region (a limit of 0 means you cannot use that family)
az vm list-usage -l northcentralus -o table
```

Set `location` and `vm_size` in `terraform/variables.tf` accordingly.

Register the resource providers once (new subscriptions have them off):

```powershell
foreach ($p in "Microsoft.Storage","Microsoft.Compute","Microsoft.Network","Microsoft.KeyVault","Microsoft.ManagedIdentity","Microsoft.DevTestLab") {
    az provider register --namespace $p --wait
}
```

## 2. Terraform state backend

```powershell
./scripts/bootstrap-backend.ps1
```

Put the printed `storage_account_name` in `terraform/backend.tf`.

## 3. OIDC identity for GitHub Actions

```powershell
./scripts/setup-github-oidc.ps1 -StateStorageAccount <storage-account-name>
```

It creates a user-assigned managed identity with two federated credentials (pull requests, `main`)
and least-privilege roles. Then, in GitHub → **Settings → Secrets and variables → Actions**:

| Name | Type | Value |
|---|---|---|
| `AZURE_CLIENT_ID` | secret | printed by the script |
| `AZURE_TENANT_ID` | secret | printed by the script |
| `AZURE_SUBSCRIPTION_ID` | secret | printed by the script |
| `TF_VAR_ADMIN_OBJECT_ID` | secret | `az ad signed-in-user show --query id -o tsv` |
| `TF_VAR_ALLOWED_SSH_CIDR` | secret | your public IP + `/32` (see <https://ifconfig.me>) |
| `TF_VAR_SSH_PUBLIC_KEY` | **variable** | content of your `.pub` SSH key |

Paste values **exactly**: a stray space or extra text causes errors like `AADSTS90002: Tenant not found`.

## 4. Create the infrastructure

Open a PR that touches `terraform/` (the plan runs as a check), then merge it. The apply workflow creates
the network, the VM (cloud-init installs k3s and k9s), the Key Vault and the VM's managed identity.
You can also start it from **Actions → Terraform Apply → Run workflow**.

```powershell
cd terraform
terraform init
terraform output          # vm_public_ip, ssh_command, key_vault_name, key_vault_uri
```

## 5. Store the database password in Key Vault

```powershell
$pw = -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 32 | ForEach-Object { [char]$_ })
az keyvault secret set --vault-name <key-vault-name> --name postgres-password --value $pw --output none
Remove-Variable pw
```

If the infrastructure was recreated, update `vaultUrl` in `k8s/secret-store/cluster-secret-store.yaml`
with `terraform output key_vault_uri`.

## 6. Bootstrap Argo CD (VM)

```powershell
ssh -i ~/.ssh/id_ed25519_azure azureuser@<vm-public-ip>
```

```bash
cloud-init status --wait          # (VM) wait until k3s is installed
kubectl get nodes                 # (VM) one node, Ready

kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts \
  -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.3/manifests/install.yaml
kubectl wait --for=condition=Available deployment --all -n argocd --timeout=300s

# The only manual GitOps step: the root app creates everything else from Git
kubectl apply -f https://raw.githubusercontent.com/JuanDiego500-sys/azure-db-platform/main/argocd/root-app.yaml
```

## 7. Verify (VM)

```bash
kubectl get applications -n argocd                    # root, postgres, external-secrets, secret-store: Synced/Healthy
kubectl get clustersecretstore,externalsecret -A      # Valid / SecretSynced
kubectl get pods -n database                          # postgres-0 1/1 Running
kubectl exec -it postgres-0 -n database -- psql -U postgres -c "\l"
kubectl exec -it postgres-0 -n database -- psql -U postgres -d vector_db -c "\dx"
```

pgvector test:

```bash
kubectl exec -it postgres-0 -n database -- psql -U postgres -d vector_db
```

```sql
CREATE TABLE items (id serial PRIMARY KEY, name text, embedding vector(3));
INSERT INTO items (name, embedding) VALUES
  ('cat', '[1, 0.9, 0]'), ('tiger', '[0.9, 1, 0.1]'), ('car', '[0, 0.1, 1]');
SELECT name, embedding <-> '[1, 1, 0]' AS distance FROM items ORDER BY distance;
```

## 8. Access the Argo CD UI (optional)

An SSH tunnel forwards your PC's port 8080 to the VM, where `kubectl port-forward` reaches Argo CD.
Keep it on **one line**. `KUBECONFIG` must be set in the command because `ssh host "cmd"` runs a
non-interactive shell, which does not load `.bashrc`:

```powershell
ssh -i ~/.ssh/id_ed25519_azure -L 8080:localhost:8080 azureuser@<vm-public-ip> "KUBECONFIG=/home/azureuser/.kube/config kubectl port-forward -n argocd svc/argocd-server 8080:443"
```

Stop any local `kubectl port-forward` on port 8080 first, or you will open a different Argo CD.

Open <https://localhost:8080>. User `admin`, password (VM):
`kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d`

## 9. Save money

```powershell
az vm deallocate -g rg-azure-db-platform -n vm-azure-db-platform   # stop paying for compute, keep everything
az vm start      -g rg-azure-db-platform -n vm-azure-db-platform   # next session
```

To delete everything: **Actions → Terraform Destroy → Run workflow** (type `destroy`). The state backend and the
OIDC identity in `rg-tfstate` are kept.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `RequestDisallowedByPolicy` or a storage account is silently missing | The region is not allowed by Azure Policy (step 1) |
| `OperationNotAllowed ... Cores quota ... Current Limit: 0` | No quota for that VM family: pick a family from `az vm list-usage` |
| `Insufficient privileges` creating an app registration | Tenant blocks app registrations: the OIDC script uses a managed identity instead |
| `AADSTS90002 Tenant not found` / `SubscriptionNotFound` in Actions | A GitHub secret was pasted wrong; re-enter it and re-run the job |
| SSH times out | Your public IP changed: update `TF_VAR_ALLOWED_SSH_CIDR` (and local `terraform.tfvars`), re-apply |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` | The VM was replaced: `ssh-keygen -R <vm-public-ip>` |
| Argo CD: `app path does not exist` | The change is not on `main` yet, or a stale cache: merge first, then *Hard Refresh* |
| `Unable to read /etc/rancher/k3s/k3s.yaml` when running `ssh host "kubectl ..."` | Non-interactive SSH does not load `.bashrc`: prefix the command with `KUBECONFIG=/home/azureuser/.kube/config` |
| Argo CD UI shows a different state than `kubectl` on the VM | Port 8080 is forwarded to another cluster (e.g. a local k3d one): stop that port-forward |
| `postgres-0` in `CreateContainerConfigError` | Secret missing: check `kubectl get externalsecret -A` and that the Key Vault secret exists |
