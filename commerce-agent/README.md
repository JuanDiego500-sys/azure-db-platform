# commerce-agent

A minimal **AI sales assistant demo** built on the [azure-db-platform](../README.md) recipe:
Terraform creates the Azure infrastructure, Argo CD deploys the apps from this repo, and secrets live in
Azure Key Vault. **Claude** drives the two apps through **MCP**.

| App | What it is | Where it runs |
|---|---|---|
| [Atomic CRM](https://github.com/marmelab/atomic-crm) (MIT) | CRM: contacts, companies, deals, notes | Frontend + MCP server in the cluster (`crm` namespace), data in **Supabase Cloud** (free tier) |
| [Quickly](https://github.com/AbdelftahZowail/Quickly) (MIT) | Cold email sequences, MCP at `/api/mcp` | Cluster (`outreach` namespace), with its own PostgreSQL |

## Architecture

```mermaid
flowchart LR
    me([Me + Claude Code]) -- "SSH tunnel<br/>(port-forward)" --> VM
    gh[(GitHub repo)] -- "Actions: Terraform (OIDC)" --> AZ
    gh -- "Actions: build images" --> ghcr[(GHCR)]

    subgraph AZ [Azure: rg-commerce-agent]
      kv[(Key Vault)]
      subgraph VM [VM 8 GB + k3s]
        argo[Argo CD] --> crm[crm: frontend + MCP]
        argo --> out[outreach: Quickly + Postgres]
        eso[External Secrets] --> crm & out
      end
    end
    argo -- pulls manifests --> gh
    VM -- pulls images --> ghcr
    eso -- managed identity --> kv
    crm -- "HTTPS" --> sb[(Supabase Cloud<br/>CRM data + OAuth)]
```

## Design choices (minimal on purpose)

- **Separate stack.** Own resource group, VM, Key Vault and Terraform state file (`commerce-agent.tfstate`).
  It can be destroyed after the demo without touching the database platform.
- **Supabase Cloud, not self-hosted.** The CRM MCP server needs the Supabase OAuth 2.1 server. That is the
  documented path, and it saves about 10 containers. Self-hosted Supabase is a later step (the 8 GB VM has room).
- **Nothing public.** The NSG allows only SSH from my IP. Every app is a `ClusterIP` service, reached through
  an SSH tunnel + `kubectl port-forward`.
- **No secrets in Git or Terraform state.** Key Vault holds 2 secrets, set by hand with `scripts/set-secrets.ps1`.

## Structure

| Folder | Contents |
|---|---|
| [`terraform/`](terraform/) | Azure: network, VM (cloud-init installs k3s + k9s), Key Vault, managed identity |
| [`argocd/`](argocd/) | App of Apps: root + one child app per component |
| [`k8s/`](k8s/) | Manifests Argo CD deploys: `secret-store/`, `outreach/`, `crm/` |
| [`images/`](images/) | Dockerfiles for the two images we build (CRM frontend with RBK branding, CRM MCP server) |
| [`supabase/`](supabase/) | Extra CRM fields: data consent and do-not-contact |
| [`scripts/`](scripts/) | Writes the secrets to Key Vault |
| [`docs/`](docs/) | Step-by-step setup guide |

Workflows live in the repo root: [`.github/workflows/commerce-agent-*.yml`](../.github/workflows/).

## How to scale it

- **More apps:** add `k8s/<app>/` + `argocd/apps/<app>.yaml`, merge. The root app picks it up.
- **More secrets:** add them to Key Vault and to an `ExternalSecret`. Git stores only their names.
- **Self-hosted Supabase:** add an Argo CD app with the community Helm chart, then point `k8s/crm/configmap.yaml` to it.
- **Public access:** enable an ingress with HTTPS and an IP allow-list (k3s ships Traefik; cloud-init disables it today).

## Getting started

See **[docs/setup-guide.md](docs/setup-guide.md)**.
