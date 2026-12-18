# k8s

Manifests that Argo CD deploys. Nothing here is applied by hand: **a merge to `main` is a deployment.**
One file per component (Service + workload together).

## secret-store/

| File | Purpose |
|---|---|
| `cluster-secret-store.yaml` | External Secrets Operator → Key Vault with the VM's managed identity. `vaultUrl` = `terraform output key_vault_uri`. |

## outreach/ (Quickly)

| File | Purpose |
|---|---|
| `externalsecret.yaml` | Secret `quickly-db` (`POSTGRES_PASSWORD` + `DATABASE_URL`) from **one** Key Vault secret, `outreach-postgres-password` |
| `postgres.yaml` | PostgreSQL 15 `StatefulSet` (2Gi PVC) + headless Service `postgres` |
| `quickly.yaml` | Quickly `azowail/quickly:v2.8.2` on port 8000 (UI, API and MCP at `/api/mcp`) |

Quickly creates its tables on startup. It runs as **1 replica with `Recreate`**, because its email scheduler
runs inside the app and two copies would send twice.

## crm/ (Atomic CRM)

| File | Purpose |
|---|---|
| `configmap.yaml` | Public settings: Supabase URL + publishable key, served to the browser as `config.js` |
| `externalsecret.yaml` | Secret `crm-mcp` (`DATABASE_URL`) from the Key Vault secret `crm-mcp-database-url` |
| `frontend.yaml` | nginx serving the CRM build (`ghcr.io/juandiego500-sys/commerce-crm`) on port 80 |
| `mcp.yaml` | MCP server (`ghcr.io/juandiego500-sys/commerce-crm-mcp`) on port 3000, endpoint `/mcp` |

## Values that change if the infrastructure is recreated

| Where | Value |
|---|---|
| `secret-store/cluster-secret-store.yaml` | `vaultUrl` → `terraform output key_vault_uri` |
| `crm/configmap.yaml` | Supabase project URL and publishable key → Supabase dashboard (Settings → API Keys) |

## Verify

```bash
kubectl get pods,pvc -n outreach
kubectl get pods -n crm
kubectl get externalsecret -A    # STATUS must be SecretSynced
```
