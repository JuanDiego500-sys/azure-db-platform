# azure-db-platform

A small **GitOps database platform on Azure**. **Terraform** builds the infrastructure, **GitHub Actions** runs it
with **OIDC** (no stored cloud credentials), and **Argo CD** deploys **PostgreSQL 18 + pgvector** into a
single-node **k3s** cluster. Passwords live only in **Azure Key Vault** and reach the cluster through the
**External Secrets Operator**, authenticated with the VM's **managed identity**.

**This repository is the single source of truth:** a merge to `main` changes Azure (Terraform) and the
cluster (Argo CD). Nothing is configured by hand except two bootstrap steps.

![Argo CD: root app with its child applications](docs/screenshots/argocd-apps.png)

## Architecture

```mermaid
flowchart LR
    dev([Me]) -- "PR / merge" --> gh[(GitHub repo<br/>source of truth)]

    subgraph GHA [GitHub Actions]
      plan[terraform plan<br/>on PR]
      apply[terraform apply<br/>on merge to main]
    end
    gh --> plan
    gh --> apply

    subgraph AZ [Azure subscription]
      state[(Storage account<br/>Terraform state)]
      kv[(Key Vault<br/>postgres-password)]
      subgraph VM [Linux VM + k3s]
        argo[Argo CD<br/>App of Apps]
        eso[External Secrets<br/>Operator]
        pg[(PostgreSQL 18 + pgvector<br/>app_db, vector_db)]
      end
    end

    plan & apply -- "OIDC (managed identity,<br/>no client secret)" --> state
    apply -- creates --> VM
    apply -- creates --> kv
    argo -- "pulls k8s/ and argocd/apps/" --> gh
    argo -- deploys --> eso & pg
    eso -- "reads with the VM's<br/>managed identity" --> kv
    eso -- "creates Secret<br/>postgres-credentials" --> pg
```

### How a change flows

| I change... | What happens |
|---|---|
| `terraform/**` | PR → `terraform plan` runs as a check → merge → `terraform apply` updates Azure |
| `k8s/**` | merge → Argo CD (polling `main`) syncs the cluster |
| `argocd/apps/*.yaml` | merge → the root app creates/removes a child Application |
| A password | `az keyvault secret set` → External Secrets Operator updates the Kubernetes Secret (hourly) |

## Tech stack

| Area | Tool |
|---|---|
| Cloud | Microsoft Azure: VM, Key Vault, Storage, managed identities |
| Infrastructure as Code | Terraform (azurerm), remote state in Azure Storage with Entra ID auth |
| CI/CD | GitHub Actions: OIDC to Azure, plan on PRs, apply on `main`, manual destroy |
| Kubernetes | k3s (single node), installed by cloud-init |
| GitOps | Argo CD, App of Apps pattern |
| Database | PostgreSQL 18 + pgvector 0.8.7 (`StatefulSet` with a persistent volume) |
| Secrets | Azure Key Vault + External Secrets Operator (Helm chart) |
| Debugging | k9s, kubectl |

## Security decisions

- **No cloud credentials in GitHub.** Actions log in with OIDC: GitHub's token is exchanged for an Azure
  token through federated credentials that only trust *pull requests* and the *main branch* of this repo.
- **Least privilege.** The CI identity is `Contributor`, plus `RBAC Administrator` **limited by a condition**
  to the two Key Vault roles Terraform assigns. The VM's identity can only **read** secrets from one vault.
- **No passwords in Git or Terraform state.** The PostgreSQL password is generated randomly and stored only in
  Key Vault; Git contains just the secret's *name*.
- **Nothing public except SSH**, restricted to my IP and key-only. PostgreSQL is a `ClusterIP` service,
  reachable only inside the cluster (or through an SSH tunnel).
- **Terraform state** is remote, with versioning, soft delete and no storage access keys.

## Repository structure

| Folder | Contents |
|---|---|
| [`terraform/`](terraform/) | Azure infrastructure: network, VM (cloud-init installs k3s + k9s), Key Vault, identities |
| [`.github/workflows/`](.github/workflows/) | Terraform plan / apply / destroy pipelines |
| [`argocd/`](argocd/) | App of Apps: the root `Application` and one child app per component |
| [`k8s/`](k8s/) | Manifests Argo CD deploys: PostgreSQL, the Key Vault `ClusterSecretStore` |
| [`scripts/`](scripts/) | One-time bootstrap: Terraform backend, GitHub OIDC identity |
| [`docs/`](docs/) | Step-by-step setup guide and screenshots |

## Roadmap

- [x] 1. Foundations: repo structure, license, tooling
- [x] 2. Terraform: network, VM, Key Vault (variables, outputs, state)
- [x] 3. Remote backend for Terraform state (Azure Storage, Entra ID auth)
- [x] 4. CI/CD with GitHub Actions (OIDC): plan on PRs, apply on `main`, manual destroy
- [x] 5. k3s + k9s on the VM via cloud-init
- [x] 6. Argo CD with the App of Apps pattern
- [x] 7. PostgreSQL 18 + pgvector (`app_db`, `vector_db`) as a StatefulSet
- [x] 8. Secrets: Azure Key Vault → External Secrets Operator (managed identity)
- [x] 9. Verification with k9s and a pgvector similarity query
- [x] 10. Documentation

**Possible next steps:** n8n as a second app using the same recipe, one database user per application,
PostgreSQL backups to Azure Blob Storage, manifest validation in CI, and migrating to the CloudNativePG operator.

## Getting started

The full walkthrough, from an empty Azure subscription to a running database, is in
**[docs/setup-guide.md](docs/setup-guide.md)**.

## Screenshots

| | |
|---|---|
| ![k9s: namespaces on the cluster](docs/screenshots/k9s-pods.png) | ![Argo CD: postgres application tree](docs/screenshots/argocd-postgres-tree.png) |
| *k9s on the VM: namespaces for Argo CD, External Secrets Operator and the database* | *Argo CD: what the `postgres` app deployed* |
| ![ExternalSecret synced](docs/screenshots/externalsecret-synced.png) | ![pgvector query](docs/screenshots/pgvector-query.png) |
| *The password synced from Key Vault* | *pgvector similarity search* |

## What I learned

**GitOps and CI/CD**
- A PR only **plans**; the **merge is the approval** and triggers the apply. Argo CD can only deploy what is
  already on `main`: I once applied the root app *before* merging and got "app path does not exist".
- A green plan does not prove the setup is right. My first apply on a new subscription failed with
  `SubscriptionNotFound` because of a bad secret, which the plan never used against an empty state.
- **Terraform state** lets a failed apply continue where it stopped: after fixing a quota error, the next apply
  created only the 2 missing resources.

**OIDC and identity**
- GitHub sends a signed token whose *subject* says which repo and branch/event is running. Azure trusts it only
  if it matches a federated credential exactly, so a fork or another branch cannot log in. There is no secret to steal.
- The IDs in the subject (`owner@id/repo@id`) are **GitHub's** IDs, not Azure's.
- When my university tenant blocked app registrations, a **user-assigned managed identity** gave me the same OIDC
  login with only subscription-level permissions.
- **Azure RBAC** (resources) and **Entra ID** (directory objects) are separate permission systems.

**Terraform and Azure**
- Some attributes force a replacement (`-/+`): changing `custom_data` (cloud-init) or the SSH key replaces the VM,
  and the shutdown schedule is replaced with it because it references the VM's ID. Adding an identity is an
  in-place update (`~`).
- A user-assigned identity survives VM replacements; a system-assigned one dies with the VM.
- "SKU not available" and "quota is 0" are different errors. Azure Policy can restrict regions.
- On Windows PowerShell, `$ErrorActionPreference = "Stop"` does not stop on failing external programs like `az`:
  check `$LASTEXITCODE`, or the script prints "Done" after a failure.

**Kubernetes**
- StatefulSet + PVC: deleting the pod keeps the data; deleting the PVC (reclaim policy `Delete`) loses it.
- PostgreSQL init scripts and `POSTGRES_PASSWORD` only apply on the **first** start, with an empty data directory.
- "Healthy" does not mean "works": a typo in a Service selector deploys fine but leaves the Service with no endpoints.
- How to read pod states: `ImagePullBackOff` (image), `CreateContainerConfigError` (missing Secret/ConfigMap),
  `CrashLoopBackOff` (the app crashes): then `kubectl describe` and `kubectl logs`.

**Habits**
- Read the whole error. Some tools print "Successfully imported" right after an `ERRO` line.
- Predict the result before running a plan or a query, then compare.

## About

Built by **Juan Diego Giraldo Ospina** ([@JuanDiego500-sys](https://github.com/JuanDiego500-sys))
as a learning and portfolio project. I used [Claude Code](https://claude.com/claude-code)
as a learning assistant: it explained concepts and reviewed my work, and I made the commits.

## License

[MIT](LICENSE)
