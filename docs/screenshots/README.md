# screenshots

Images used in the main [README](../../README.md). Save them as PNG with **exactly** these names.

| File | What to capture | How |
|---|---|---|
| `argocd-apps.png` | Argo CD *Applications* page: `root`, `postgres`, `external-secrets`, `secret-store`, all Synced/Healthy | UI through the SSH tunnel (see [setup guide, step 8](../setup-guide.md#8-access-the-argo-cd-ui-optional)) |
| `argocd-postgres-tree.png` | The `postgres` app opened: StatefulSet, Pod, PVC, Service, ConfigMap, ExternalSecret, Secret | Click the `postgres` tile |
| `k9s-pods.png` | k9s namespaces view (argocd, external-secrets, database, kube-system) | (VM) `k9s`, then `:ns` |
| `externalsecret-synced.png` | `kubectl get clustersecretstore,externalsecret -A` showing `Valid` and `SecretSynced` | (VM) terminal |
| `pgvector-query.png` | The similarity query result (`cat`, `tiger`, `car`) | (VM) `psql` in `vector_db` |

Before taking them: never capture a password, the `argocd-initial-admin-secret` value, or a decoded Secret.
