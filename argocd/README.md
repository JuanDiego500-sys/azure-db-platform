# argocd

Bootstrap configuration for **Argo CD**, the GitOps controller that runs inside the k3s cluster.

This folder uses the **App of Apps** pattern: one root `Application` creates one child
`Application` per component.

| File | What it does |
|---|---|
| `root-app.yaml` | Root `Application`. Watches `argocd/apps/` and creates every child Application found there. The only manifest applied by hand. |
| `apps/postgres.yaml` | Child `Application`: PostgreSQL + pgvector from `k8s/database/` into the `database` namespace. |
| `apps/external-secrets.yaml` | Child `Application`: External Secrets Operator from its official **Helm chart** (pinned `2.15.0`) into the `external-secrets` namespace. |
| `apps/secret-store.yaml` | Child `Application`: the `ClusterSecretStore` (Key Vault connection) from `k8s/secret-store/`. |

```
root ──► argocd/apps/postgres.yaml ──► k8s/database/ (StatefulSet, Service, ConfigMap)
```

**To add a component:** add its manifests (e.g. `k8s/<component>/`), add a child Application
in `argocd/apps/`, open a PR and merge. The root app picks it up automatically.

All Applications use auto-sync with `prune` and `selfHeal`. None of them has the
`resources-finalizer`, so deleting an Application **orphans** its resources instead of
deleting them (important for the database and its PVC).

## Why this folder is outside `k8s/`

`k8s/` is *what* Argo CD deploys. This folder holds the instructions that tell Argo CD *where to look*.
`root-app.yaml` is the only manifest applied by hand (the "chicken-and-egg" step). After that, every change goes through Git.

## Bootstrap (once per cluster)

```powershell
# 1. Install Argo CD (pinned version, non-HA: single-node cluster)
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.3/manifests/install.yaml

# 2. Point Argo CD at this repo (root app -> creates the child apps)
kubectl apply -f argocd/root-app.yaml
```

## Open the web UI

```powershell
# Forward local port 8080 to the Argo CD server (leave this terminal open)
kubectl port-forward svc/argocd-server -n argocd 8080:443

# Initial password for user "admin"
$b64 = kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}"
[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b64))
```

Then open <https://localhost:8080> (accept the self-signed certificate warning).
