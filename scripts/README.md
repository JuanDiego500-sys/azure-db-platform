# scripts

Helper scripts.

| Script | What it does |
|---|---|
| `bootstrap-backend.ps1` | Creates the Azure Storage account that holds the Terraform state (run once, before the first `terraform init`) |
| `setup-github-oidc.ps1` | Creates the managed identity, OIDC federated credentials and role assignments that let GitHub Actions run Terraform (run once per subscription, after the backend) |
