# Setup guide

From zero to Claude driving the CRM and Quickly. It assumes the platform's one-time setup already exists:
the Terraform state storage account, the GitHub OIDC identity and the GitHub secrets
(see the [platform setup guide](../../docs/setup-guide.md)).

**Two PRs, in this order** (Argo CD and the workflows only see what is on `main`):
1. `terraform/` + the terraform workflows → infrastructure (step 2)
2. everything else, with the Supabase values filled in → images + apps (step 4)

**Logins you will need:** `az login` (Azure), a Supabase account (browser), SSH key `~/.ssh/id_ed25519_azure`.

## 1. Supabase Cloud project (CRM data + login)

1. Create a free project at <https://supabase.com/dashboard>.
2. Load the Atomic CRM schema from a checkout of the same version as the image:

   ```powershell
   git clone --depth 1 --branch v2.0.0 https://github.com/marmelab/atomic-crm.git $HOME\atomic-crm
   cd $HOME\atomic-crm
   npm ci
   npx supabase login
   npx supabase link --project-ref <project-ref>
   npx supabase db push
   npx supabase functions deploy
   ```

3. **SQL editor:** run [`../supabase/consent.sql`](../supabase/consent.sql).
4. **Authentication → URL configuration:** Site URL = `http://localhost:8080` (the CRM through port-forward).
5. **Authentication → OAuth Server:** enable it, Authorization Path = `/#/oauth/consent`, allow dynamic OAuth apps.
6. **JWT Keys:** use asymmetric keys (ECC P-256), as the MCP server README asks.
7. Copy the project URL and the **publishable** key into `k8s/crm/configmap.yaml`.
8. **Connect → Session pooler:** copy the connection string. You need it in step 3. Do not save it in a file.

## 2. Azure infrastructure (Terraform through GitHub Actions)

```powershell
git switch main; git pull
git switch -c feat/commerce-agent
# PR 1: commit commerce-agent/terraform + .github/workflows/commerce-agent-*.yml, push, open a PR
```

- The PR runs `commerce-agent-terraform`: read the plan (14 resources to add, 0 to change/destroy).
- Merge → the same workflow applies. Outputs: VM IP, Key Vault name and URI.
- Optional check before the merge, to confirm the 8 GB VM size is allowed:
  `az vm list-skus -l northcentralus --size Standard_B2as_v2 -o table`

## 3. Secrets in Key Vault

```powershell
cd commerce-agent
./scripts/set-secrets.ps1 -VaultName <key_vault_name>
```

Then put the vault name in `k8s/secret-store/cluster-secret-store.yaml`.

## 4. Images

PR 2: fill the placeholders (see [`../k8s/README.md`](../k8s/README.md#values-that-change-if-the-infrastructure-is-recreated)) and merge.
The merge runs `commerce-agent-images` (tag `0.1.0`). When it is green: GitHub → your profile →
**Packages** → make `commerce-crm` and `commerce-crm-mcp` **public**. Until then the CRM pods show `ImagePullBackOff`.

## 5. Argo CD on the VM

```powershell
ssh -i ~/.ssh/id_ed25519_azure azureuser@<vm_public_ip>
```

```bash
cloud-init status --wait          # k3s is ready when this says "done"
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.3/manifests/install.yaml
kubectl apply -f https://raw.githubusercontent.com/JuanDiego500-sys/azure-db-platform/main/commerce-agent/argocd/root-app.yaml
k9s                               # watch: argocd, external-secrets, outreach, crm
```

## 6. Open the apps (SSH tunnel + port-forward)

From the laptop, one tunnel for the three ports:

```powershell
ssh -i ~/.ssh/id_ed25519_azure -L 8000:localhost:8000 -L 8080:localhost:8080 -L 3000:localhost:3000 azureuser@<vm_public_ip>
```

Inside that SSH session:

```bash
kubectl port-forward -n outreach svc/quickly 8000:8000 &
kubectl port-forward -n crm svc/crm-frontend 8080:80 &
kubectl port-forward -n crm svc/crm-mcp 3000:3000 &
```

| URL | App |
|---|---|
| <http://localhost:8080> | RBK CRM (first visit: create the admin user) |
| <http://localhost:8000> | Quickly |

**Quickly first run:** registration asks for a one-time setup code, printed in the logs:

```bash
kubectl logs -n outreach deploy/quickly | grep -i "setup code"
```

Then in Quickly: **Inboxes → Add Inbox → SMTP** with Gmail (`smtp.gmail.com`, port 587, a Gmail app password),
and **Settings → API Keys** to create the key for MCP (it is shown only once).

## 7. Connect Claude Code (with the tunnel open)

```powershell
claude mcp add --transport http atomic-crm http://localhost:3000/mcp
claude mcp add --transport http quickly http://localhost:8000/api/mcp --header "X-API-Key: <quickly-api-key>"
```

`atomic-crm` opens the browser for the Supabase OAuth login. Check with `/mcp` inside Claude Code.
Check the flags against `claude mcp add --help` before running.

## 8. Stop paying

```powershell
az vm deallocate -g rg-commerce-agent -n vm-commerce-agent   # end of every session
az vm start      -g rg-commerce-agent -n vm-commerce-agent   # next session
```

After the demo: run the **commerce-agent-terraform-destroy** workflow (type `destroy`), and pause the Supabase project.

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| `ImagePullBackOff` in `crm` | Images workflow not finished yet, or the GHCR package is still private |
| `CreateContainerConfigError` | The Secret does not exist yet: `kubectl get externalsecret -A` (Key Vault secret missing or wrong `vaultUrl`) |
| Quickly `CrashLoopBackOff` right after the first sync | Postgres was not ready yet; it recovers by itself |
| CRM MCP fails to connect to the database | Direct Supabase URL (IPv6-only) used instead of the session pooler one |
