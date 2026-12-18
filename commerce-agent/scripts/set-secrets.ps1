# Writes the commerce-agent secrets to Azure Key Vault (run once per vault).
# Values never touch Git or the Terraform state.
# Needs: az login, and "Key Vault Secrets Officer" on the vault (Terraform gives it to you).
# Usage: ./scripts/set-secrets.ps1 -VaultName (terraform -chdir=terraform output -raw key_vault_name)
param(
    [Parameter(Mandatory)] [string] $VaultName
)

# 1. Quickly's Postgres password: random, letters and digits only (it goes inside a URL).
$pw = -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 32 | ForEach-Object { [char]$_ })
az keyvault secret set --vault-name $VaultName --name outreach-postgres-password --value $pw --output none
if ($LASTEXITCODE -ne 0) { throw "Failed to set outreach-postgres-password" }
Remove-Variable pw

# 2. Supabase connection string for the CRM MCP server (Supabase: Connect -> Session pooler).
$secure = Read-Host "Supabase session pooler URL (postgresql://postgres.<ref>:<password>@...:5432/postgres)" -AsSecureString
$url = [Net.NetworkCredential]::new("", $secure).Password
az keyvault secret set --vault-name $VaultName --name crm-mcp-database-url --value $url --output none
if ($LASTEXITCODE -ne 0) { throw "Failed to set crm-mcp-database-url" }
Remove-Variable url, secure

Write-Host "Secrets set in $VaultName"
