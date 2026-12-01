# azure-db-platform

A GitOps platform on Azure: **Terraform** builds the infrastructure, **GitHub Actions** runs it,
and **Argo CD** deploys **PostgreSQL** (with **pgvector**) into a lightweight Kubernetes cluster.
This repository is the single source of truth.

> 🚧 **Work in progress.**
> Phases 1–4 run on Azure. While I set up a new Azure subscription, phases 5–10 are built and tested
> on a **local k3s cluster** ([k3d](https://k3d.io) on Docker Desktop). The `k8s/` and `argocd/` manifests
> are the same ones the Azure VM will use. See the [roadmap](#roadmap) for current status.

## Architecture

```
GitHub (source of truth)
 ├── terraform/  ──► GitHub Actions ──► Azure: VM + Key Vault + network
 └── k8s/        ──► Argo CD (on the VM) ──► PostgreSQL (app_db + vector_db)
                                              ▲
                     Azure Key Vault ──► External Secrets Operator
```

## Tech stack

| Area | Tool |
|---|---|
| Cloud | Microsoft Azure (VM, Key Vault, Storage) |
| Infrastructure as Code | Terraform |
| CI/CD | GitHub Actions (OIDC to Azure, no stored secrets) |
| Kubernetes | k3s (single node, inside the VM) |
| GitOps | Argo CD |
| Database | PostgreSQL + pgvector |
| Secrets | Azure Key Vault + External Secrets Operator |
| Debugging | k9s |

## Repository structure

| Folder | Contents |
|---|---|
| [`terraform/`](terraform/) | Azure infrastructure as code |
| [`k8s/`](k8s/) | Kubernetes manifests that Argo CD deploys |
| [`argocd/`](argocd/) | Argo CD "App of Apps": the root `Application` and one child app per component |
| [`.github/workflows/`](.github/workflows/) | CI/CD pipelines |
| [`docs/`](docs/) | Guides, diagrams, and screenshots |
| [`scripts/`](scripts/) | Helper scripts |

## Roadmap

- [x] 1. Foundations: repo structure, license, tooling
- [x] 2. Local Terraform: network, VM, Key Vault
- [x] 3. Remote backend for Terraform state (Azure Storage, Entra ID auth)
- [x] 4. CI/CD with GitHub Actions (OIDC): plan on PRs, apply on `main`, manual destroy
- [ ] 5. k3s on the VM: cloud-init code written (draft PR), apply pending the new Azure subscription; tested locally with k3d
- [x] 6. Argo CD (GitOps): App of Apps, one `Application` per component, synced from `main` (local cluster)
- [x] 7. PostgreSQL 18 + pgvector (`app_db`, `vector_db`) as a StatefulSet, deployed by Argo CD (local cluster)
- [ ] 8. Secrets with Azure Key Vault
- [ ] 9. Verification with k9s
- [ ] 10. Final documentation

## Run it locally (no Azure needed)

```powershell
# Requires Docker Desktop, k3d and kubectl
k3d cluster create dbplat --image rancher/k3s:v1.36.6-k3s1 --k3s-arg "--disable=traefik@server:0"
```

Then install Argo CD and apply the root `Application` as described in [`argocd/README.md`](argocd/README.md).

## About

Built by **Juan Diego Giraldo Ospina** ([@JuanDiego500-sys](https://github.com/JuanDiego500-sys))
as a learning and portfolio project. I used [Claude Code](https://claude.com/claude-code)
as a learning assistant: it explained concepts and reviewed my work, and I wrote and committed the code.

## License

[MIT](LICENSE)