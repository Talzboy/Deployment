param(
    [Parameter(Mandatory = $true)]
    [string]$SubscriptionId,

    [Parameter(Mandatory = $true)]
    [string]$ResourceGroup,

    [Parameter(Mandatory = $true)]
    [string]$Location,

    [Parameter(Mandatory = $true)]
    [string]$AppName,

    [Parameter(Mandatory = $true)]
    [string]$PlanName,

    [Parameter(Mandatory = $true)]
    [string]$Runtime,

    [Parameter(Mandatory = $true)]
    [string]$Sku,

    [Parameter(Mandatory = $true)]
    [string]$MongoDbUri,

    [Parameter(Mandatory = $true)]
    [string]$JwtSecret,

    [Parameter(Mandatory = $true)]
    [string]$RepoPath,

    [string]$Branch = 'main'
)

$ErrorActionPreference = 'Stop'

if (-not (Get-Command az -ErrorAction SilentlyContinue)) {
    throw 'Azure CLI is not installed. Install it from https://aka.ms/installazurecliwindows'
}

if (-not (Test-Path $RepoPath)) {
    throw "RepoPath not found: $RepoPath"
}

Write-Host 'Logging into Azure if needed...'
az account show | Out-Null 2>$null
if ($LASTEXITCODE -ne 0) {
    az login | Out-Null
}

Write-Host 'Selecting subscription...'
az account set --subscription $SubscriptionId

Write-Host 'Creating resource group if needed...'
az group create --name $ResourceGroup --location $Location | Out-Null

Write-Host 'Creating App Service plan if needed...'
az appservice plan create --name $PlanName --resource-group $ResourceGroup --location $Location --sku $Sku --is-linux | Out-Null

Write-Host 'Creating Web App if needed...'
az webapp create --resource-group $ResourceGroup --plan $PlanName --name $AppName --runtime $Runtime | Out-Null

$appUrl = "https://$AppName.azurewebsites.net"

Write-Host 'Applying app settings...'
az webapp config appsettings set --resource-group $ResourceGroup --name $AppName --settings NODE_ENV=production MONGODB_URI=$MongoDbUri JWT_SECRET=$JwtSecret CLIENT_URL=$appUrl SCM_DO_BUILD_DURING_DEPLOYMENT=true | Out-Null

Write-Host 'Configuring local git deployment...'
$deploymentInfo = az webapp deployment source config-local-git --name $AppName --resource-group $ResourceGroup | ConvertFrom-Json
$gitUrl = $deploymentInfo.url

Push-Location $RepoPath
try {
    $hasAzureRemote = git remote | Select-String '^azure$'
    if (-not $hasAzureRemote) {
        git remote add azure $gitUrl
    } else {
        git remote set-url azure $gitUrl
    }

    Write-Host 'Pushing repository to Azure...'
    git push azure $Branch
}
finally {
    Pop-Location
}

Write-Host "Deployment submitted. App URL: $appUrl"
Write-Host 'If MongoDB Atlas access is restricted, add the Azure Web App outbound IPs to Atlas Network Access.'
