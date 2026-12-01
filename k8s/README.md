# k8s

Kubernetes manifests that **Argo CD** watches and deploys to the k3s cluster.
Nothing here is applied by hand: **a merge to `main` is a deployment.**

## database/

PostgreSQL 18 with the [pgvector](https://github.com/pgvector/pgvector)
git pull
git switch -c docs/k8s-readme

Replace the content of k8s/README.md with:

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

### Things to know

- **Init SQL runs only once**, when the data directory is empty. Editing the
  ConfigMap later does not change an existing database.
- **PostgreSQL 18+** stores data under `/var/lib/postgresql/18/docker`, so the
  volume is mounted at `/var/lib/postgresql` (not `/var/lib/postgresql/data`).
- **The password is not in Git.** The StatefulSet reads it from the Secret
  `postgres-credentials`. For now it is created by hand; in Phase 8 the
  External Secrets Operator creates it from Azure Key Vault.

### Prerequisite (until Phase 8)

```powershell
kubectl create namespace database
kubectl create secret generic postgres-credentials -n database --from-literal=POSTGRES_PASSWORD=<password>
```

### Verify

```powershell
kubectl get pods,pvc -n database
kubectl exec -it postgres-0 -n database -- psql -U postgres -c "\l"
kubectl exec -it postgres-0 -n database -- psql -U postgres -d vector_db -c "\dx"
```