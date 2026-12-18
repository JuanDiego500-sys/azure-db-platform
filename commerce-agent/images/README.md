# images

Container images built by [`.github/workflows/commerce-agent-images.yml`](../../.github/workflows/commerce-agent-images.yml)
and pushed to GHCR. Quickly and PostgreSQL use published images, so they are not here.

| Folder | Image | What it does |
|---|---|---|
| `crm/` | `ghcr.io/juandiego500-sys/commerce-crm` | Clones Atomic CRM `v2.0.0`, adds RBK branding (`App.tsx`, `rbk-theme.css`, `rbk-logo.svg`), builds it and serves it with nginx |
| `crm-mcp/` | `ghcr.io/juandiego500-sys/commerce-crm-mcp` | Clones and builds `marmelab/atomic-crm-mcp`, runs it with Node on port 3000 |

- The images contain **no secrets**: the CRM reads `config.js` (mounted from a ConfigMap) and the MCP server
  reads `DATABASE_URL` from a Kubernetes Secret.
- **Branding:** replace `rbk-logo.svg` and the color in `rbk-theme.css` with the official ones.
- **Tags:** `VERSION` from the workflow (`0.1.0`, used by `k8s/crm/*.yaml`) + `sha-<short commit>`. For a new version, bump both in the same PR.
- After the first build, make both packages **public** (GitHub → Packages → Package settings), or the cluster
  needs an image pull secret.

Build locally (optional, needs Docker running):

```powershell
docker build -t commerce-crm images/crm
docker build -t commerce-crm-mcp images/crm-mcp
```
