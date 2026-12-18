# workflows

GitHub Actions pipelines for Terraform. All of them log in to Azure with **OIDC**: no client secret is stored
in GitHub. The identity is a user-assigned managed identity created by
[`scripts/setup-github-oidc.ps1`](../../scripts/setup-github-oidc.ps1).

| Workflow | Trigger | What it does |
|---|---|---|
| `terraform-plan.yml` | Pull request to `main` touching `terraform/**` or a terraform workflow | `fmt -check`, `validate`, `plan` (a check on the PR) |
| `terraform-apply.yml` | Push to `main` touching `terraform/**`, or manual *Run workflow* | `plan -out=tfplan`, then `apply tfplan` |
| `terraform-destroy.yml` | Manual only, on `main`, typing `destroy` to confirm | `plan -destroy -out=tfplan`, then `apply tfplan` |

**commerce-agent** (separate stack in [`commerce-agent/`](../../commerce-agent/), its own state file):

| Workflow | Trigger | What it does |
|---|---|---|
| `commerce-agent-terraform.yml` | PR or push to `main` touching `commerce-agent/terraform/**` | `fmt`, `validate`, `plan`; `apply` only on `main` |
| `commerce-agent-terraform-destroy.yml` | Manual only, on `main`, typing `destroy` | Destroys the commerce-agent stack |
| `commerce-agent-images.yml` | Push to `main` touching `commerce-agent/images/**`, or manual | Builds the CRM and CRM MCP images, pushes them to GHCR (`sha-xxxxxxx` tags) |

The federated credentials trust only this repository's **pull requests** (plan) and the **`main` branch**
(apply/destroy), so a fork or another branch cannot log in.

Required secrets/variables are listed in the [setup guide](../../docs/setup-guide.md#3-oidc-identity-for-github-actions).
