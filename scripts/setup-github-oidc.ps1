# setup-github-oidc.ps1
#
# Lets GitHub Actions log in to Azure with OIDC (no stored client secret).
# Run it ONCE per subscription, after bootstrap-backend.ps1.
#
# What it creates:
#   1. A user-assigned managed identity (the identity GitHub Actions uses).
#      Why not an app registration? Azure for Students lives in a university
#      tenant where normal users may not register apps ("Insufficient privileges").
#      A managed identity is an Azure RESOURCE, so being subscription Owner is
#      enough, and it supports the same OIDC federated credentials.
#      It lives in rg-tfstate so `terraform destroy` can never delete it.
#   2. Two federated credentials (which GitHub runs may use that identity):
#        github-pr   -> any pull_request workflow in this repo   (terraform plan)
#        github-main -> workflows running on the main branch     (terraform apply/destroy)
#   3. Role assignments for the identity:
#        Contributor                         on the subscription  (create resources)
#        Role Based Access Control Administrator on the subscription, LIMITED by a
#          condition to Key Vault Secrets Officer / Secrets User  (Terraform assigns those)
#        Storage Blob Data Contributor       on the state storage account (read/write tfstate)
#
# Usage (from the repo root, logged in with `az login`):
#   ./scripts/setup-github-oidc.ps1 -StateStorageAccount sttfstatexxxxxx
#
# Safe to re-run: it reuses what already exists.

param(
    [Parameter(Mandatory = $true)]
    [string]$StateStorageAccount,
    [string]$StateResourceGroup = "rg-tfstate",
    [string]$IdentityName       = "id-github-azure-db-platform",
    [string]$GitHubRepo         = "JuanDiego500-sys/azure-db-platform"
)

$ErrorActionPreference = "Stop"

# `az` is an external program: check its exit code after each call
# (see bootstrap-backend.ps1 for the full explanation).
function Assert-LastCommand([string]$What) {
    if ($LASTEXITCODE -ne 0) { throw "FAILED: $What (exit code $LASTEXITCODE). Read the az error above." }
}

$subscriptionId = az account show --query id -o tsv;       Assert-LastCommand "read subscription"
$tenantId       = az account show --query tenantId -o tsv; Assert-LastCommand "read tenant"
$subScope       = "/subscriptions/$subscriptionId"

# --- 1. User-assigned managed identity ---------------------------------------
Write-Host "==> Managed identity $IdentityName (in $StateResourceGroup)"
$location = az group show -n $StateResourceGroup --query location -o tsv; Assert-LastCommand "read resource group"
az identity create -n $IdentityName -g $StateResourceGroup -l $location --output none
Assert-LastCommand "create managed identity"   # create is idempotent: it returns the existing one
$clientId = az identity show -n $IdentityName -g $StateResourceGroup --query clientId -o tsv;    Assert-LastCommand "read client id"
$spId     = az identity show -n $IdentityName -g $StateResourceGroup --query principalId -o tsv; Assert-LastCommand "read principal id"

# --- 2. Federated credentials ------------------------------------------------
# GitHub sends a token whose "subject" says which repo/event/branch is running.
# This repo uses GitHub's IMMUTABLE subject format: owner@ownerId/repo@repoId
# (the IDs are GitHub's, not Azure's). The old "repo:owner/repo:..." format
# failed with AADSTS700213, so we build the immutable one from GitHub's public API.
$owner, $repo = $GitHubRepo.Split("/")
$ghRepo   = Invoke-RestMethod "https://api.github.com/repos/$GitHubRepo"
$subjectPrefix = "repo:$owner@$($ghRepo.owner.id)/$repo@$($ghRepo.id)"

$credentials = @(
    @{ name = "github-pr";   subject = "$($subjectPrefix):pull_request" },
    @{ name = "github-main"; subject = "$($subjectPrefix):ref:refs/heads/main" }
)

foreach ($cred in $credentials) {
    Write-Host "==> Federated credential $($cred.name) ($($cred.subject))"
    # create-or-update: safe to re-run
    az identity federated-credential create --name $cred.name `
        --identity-name $IdentityName -g $StateResourceGroup `
        --issuer "https://token.actions.githubusercontent.com" `
        --subject $cred.subject `
        --audiences "api://AzureADTokenExchange" --output none
    Assert-LastCommand "create federated credential $($cred.name)"
}

# --- 3. Role assignments -----------------------------------------------------
function Add-RoleAssignment([string]$Role, [string]$Scope, [string]$Condition = "") {
    Write-Host "==> Role '$Role'"
    $found = az role assignment list --assignee $spId --role $Role --scope $Scope --query "[0].id" -o tsv
    Assert-LastCommand "list role assignments"
    if ($found) { Write-Host "    already assigned"; return }

    $roleArgs = @("role", "assignment", "create",
        "--assignee-object-id", $spId, "--assignee-principal-type", "ServicePrincipal",
        "--role", $Role, "--scope", $Scope, "--output", "none")
    if ($Condition) { $roleArgs += @("--condition", $Condition, "--condition-version", "2.0") }
    az @roleArgs
    Assert-LastCommand "assign $Role"
}

Add-RoleAssignment -Role "Contributor" -Scope $subScope

# Terraform must assign "Key Vault Secrets Officer" (to me) and later
# "Key Vault Secrets User" (to the VM). Contributor cannot assign roles, so the
# SP also gets RBAC Administrator, but ONLY for those two roles (least privilege).
$kvSecretsOfficer = "b86a8fe4-44ce-4948-aee5-eccb2c155cd7"
$kvSecretsUser    = "4633458b-17de-408a-b874-0445c86b69e6"
$allowed = "$kvSecretsOfficer, $kvSecretsUser"
$condition = "((!(ActionMatches{'Microsoft.Authorization/roleAssignments/write'})) OR " +
             "(@Request[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {$allowed})) AND " +
             "((!(ActionMatches{'Microsoft.Authorization/roleAssignments/delete'})) OR " +
             "(@Resource[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {$allowed}))"
Add-RoleAssignment -Role "Role Based Access Control Administrator" -Scope $subScope -Condition $condition

$stateScope = az storage account show -n $StateStorageAccount -g $StateResourceGroup --query id -o tsv
Assert-LastCommand "read state storage account id"
Add-RoleAssignment -Role "Storage Blob Data Contributor" -Scope $stateScope

# --- Output ------------------------------------------------------------------
Write-Host ""
Write-Host "Done. Set these GitHub Actions secrets (Settings > Secrets and variables > Actions):"
Write-Host "  AZURE_CLIENT_ID       = $clientId   (the managed identity's client id)"
Write-Host "  AZURE_TENANT_ID       = $tenantId"
Write-Host "  AZURE_SUBSCRIPTION_ID = $subscriptionId"
Write-Host "Also update TF_VAR_ADMIN_OBJECT_ID (your user id) and TF_VAR_ALLOWED_SSH_CIDR (your IP/32)."
