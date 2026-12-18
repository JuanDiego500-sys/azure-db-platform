# k8s

Kubernetes manifests that **Argo CD** watches and deploys to the k3s cluster.
Nothing here is applied by hand: **a merge to `main` is a deployment.**

## database/

PostgreSQL 18 with the [pgvector](https://github.com/pgvector/pgvector) extension.

| File | Object | Purpose |
|---|---|---|
| `configmap-init.yaml` | ConfigMap | Init SQL: creates `app_db` and `vector_db`, enables `vector` in `vector_db` |
| `statefulset.yaml` | StatefulSet + PVC | Runs PostgreSQL (`pgvector/pgvector:0.8.7-pg18-trixie`) with a 1Gi persistent disk |
| `service.yaml` | Service (headless) | Stable DNS name: `postgres.database.svc.cluster.local:5432` |
| `externalsecret.yaml` | ExternalSecret | External Secrets Operator creates the Secret `postgres-credentials` from the Key Vault secret `postgres-password` |

### Things to know

- **Init SQL runs only once**, when the data directory is empty. Editing the
  ConfigMap later does not change an existing database.
- **PostgreSQL 18+** stores data under `/var/lib/postgresql/18/docker`, so the
  volume is mounted at `/var/lib/postgresql` (not `/var/lib/postgresql/data`).
- **The password is not in Git.** It lives in Azure Key Vault. External Secrets
  Operator copies it into the Secret `postgres-credentials`, which the StatefulSet reads.
- **`POSTGRES_PASSWORD` is only used on the first start.** Changing it in Key Vault
  later updates the Secret, but NOT the password inside the database
  (that needs `ALTER USER postgres PASSWORD ...`).
- **Deleting the PVC deletes the data.** The `local-path` storage class uses
  reclaim policy `Delete`: a new empty disk is created and the init SQL runs again.

### Prerequisite

The password must exist in Key Vault (once per vault; you need *Key Vault Secrets Officer*):

```powershell
$pw = -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 32 | ForEach-Object { [char]$_ })
az keyvault secret set --vault-name <key-vault-name> --name postgres-password --value $pw --output none
Remove-Variable pw
```

### Verify

```powershell
kubectl get pods,pvc -n database
kubectl exec -it postgres-0 -n database -- psql -U postgres -c "\l"
kubectl exec -it postgres-0 -n database -- psql -U postgres -d vector_db -c "\dx"
```

## secret-store/

| File | Object | Purpose |
|---|---|---|
| `cluster-secret-store.yaml` | ClusterSecretStore | Connects External Secrets Operator to Azure Key Vault using the VM's **managed identity** (no stored credentials). `vaultUrl` comes from `terraform output key_vault_uri`. |
