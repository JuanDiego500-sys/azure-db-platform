# argocd

App of Apps for the commerce-agent cluster (same pattern as the platform's [`argocd/`](../../argocd/)).

| File | Deploys | Namespace |
|---|---|---|
| `root-app.yaml` | Every file in `argocd/apps/`. The only manifest applied by hand. | `argocd` |
| `apps/external-secrets.yaml` | External Secrets Operator (Helm chart `2.15.0`) | `external-secrets` |
| `apps/secret-store.yaml` | `k8s/secret-store/`: connection to Key Vault | `external-secrets` |
| `apps/outreach.yaml` | `k8s/outreach/`: Quickly + PostgreSQL | `outreach` |
| `apps/crm.yaml` | `k8s/crm/`: Atomic CRM frontend + MCP server | `crm` |

## Bootstrap (once, on the VM)

```bash
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.3/manifests/install.yaml
kubectl apply -f root-app.yaml   # copy the file to the VM first, or use the raw GitHub URL
```

Argo CD only deploys what is on `main`: **merge first, then apply the root app.**
