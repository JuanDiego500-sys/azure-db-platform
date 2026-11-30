# argocd

Bootstrap configuration for **Argo CD**, the GitOps controller that runs inside the k3s cluster.

| File | What it does |
|---|---|
| `application.yaml` | Argo CD `Application` that watches the `k8s/` folder on the `main` branch and keeps the cluster in sync with it (auto-sync, prune, self-heal). |

## Why this folder is outside `k8s/`

`k8s/` is *what* Argo CD deploys. This folder holds the instruction that tells Argo CD *where to look*.
It is the only manifest applied by hand (the "chicken-and-egg" step). After that, every change goes through Git.

## Bootstrap (once per cluster)

```powershell
# 1. Install Argo CD (pinned version, non-HA: single-node cluster)
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.3/manifests/install.yaml

# 2. Point Argo CD at this repo
kubectl apply -f argocd/application.yaml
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
