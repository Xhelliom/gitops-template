# ========================================
# 🔄 Script de réconciliation FluxCD (template)
# ========================================
# Force la réconciliation des ressources FluxCD.
# Adapté au template : myapp-gitops, myapp-staging, myapp-production, myapp-backend-*.

param(
    [switch]$Staging,
    [switch]$Production,
    [switch]$All,
    [switch]$WithSource,
    [string]$Resource = "all",
    [switch]$Help
)

$GIT_REPO_NAME = if ($env:GIT_REPO_NAME) { $env:GIT_REPO_NAME } else { "myapp-gitops" }
$KUSTOMIZATION_STAGING = if ($env:KUSTOMIZATION_STAGING) { $env:KUSTOMIZATION_STAGING } else { "myapp-staging" }
$KUSTOMIZATION_PRODUCTION = if ($env:KUSTOMIZATION_PRODUCTION) { $env:KUSTOMIZATION_PRODUCTION } else { "myapp-production" }
$IMAGE_REPO_BACKEND_STAGING = if ($env:IMAGE_REPO_BACKEND_STAGING) { $env:IMAGE_REPO_BACKEND_STAGING } else { "myapp-backend-staging" }
$IMAGE_REPO_BACKEND_PROD = if ($env:IMAGE_REPO_BACKEND_PROD) { $env:IMAGE_REPO_BACKEND_PROD } else { "myapp-backend" }
$IMAGE_POLICY_BACKEND_STAGING = if ($env:IMAGE_POLICY_BACKEND_STAGING) { $env:IMAGE_POLICY_BACKEND_STAGING } else { "myapp-backend-staging" }
$IMAGE_POLICY_BACKEND_PROD = if ($env:IMAGE_POLICY_BACKEND_PROD) { $env:IMAGE_POLICY_BACKEND_PROD } else { "myapp-backend" }

function Show-Help {
    Write-Host @"
Usage: .\flux-reconcile.ps1 [OPTIONS] [RESOURCE]

Options:
    -Staging              Réconcilier uniquement staging
    -Production           Réconcilier uniquement production
    -All                  Réconcilier tous les environnements (défaut)
    -WithSource           Synchroniser avec la source Git avant réconciliation
    -Help                 Affiche cette aide

Ressources: kustomization | image-repository | image-policy | git-repository | all

Exemples:
    .\flux-reconcile.ps1 -Staging
    .\flux-reconcile.ps1 -Production -WithSource
"@
}

function Test-Prerequisites {
    if (-not (Get-Command flux -ErrorAction SilentlyContinue)) {
        Write-Host "❌ Flux CLI n'est pas installé" -ForegroundColor Red
        exit 1
    }
    if (-not (Get-Command kubectl -ErrorAction SilentlyContinue)) {
        Write-Host "❌ kubectl n'est pas installé" -ForegroundColor Red
        exit 1
    }
}

function Start-KustomizationReconciliation {
    param([string]$Name, [bool]$WithSource)
    Write-Host "🔄 Kustomization: $Name" -ForegroundColor Yellow
    if ($WithSource) { flux reconcile kustomization $Name --with-source }
    else { flux reconcile kustomization $Name }
    if ($LASTEXITCODE -eq 0) { Write-Host "✅ $Name" -ForegroundColor Green }
}

function Start-ImageRepositoryReconciliation { param([string]$Name)
    Write-Host "🔄 ImageRepository: $Name" -ForegroundColor Yellow
    flux reconcile image repository $Name
    if ($LASTEXITCODE -eq 0) { Write-Host "✅ $Name" -ForegroundColor Green }
}

function Start-ImagePolicyReconciliation { param([string]$Name)
    Write-Host "🔄 ImagePolicy: $Name" -ForegroundColor Yellow
    flux reconcile image policy $Name
    if ($LASTEXITCODE -eq 0) { Write-Host "✅ $Name" -ForegroundColor Green }
}

function Start-GitRepositoryReconciliation { param([string]$Name)
    Write-Host "🔄 GitRepository: $Name" -ForegroundColor Yellow
    flux reconcile source git $Name
    if ($LASTEXITCODE -eq 0) { Write-Host "✅ $Name" -ForegroundColor Green }
}

function Start-StagingReconciliation {
    param([string]$Resource, [bool]$WithSource)
    Write-Host "`n🧪 STAGING" -ForegroundColor Green
    switch ($Resource.ToLower()) {
        "kustomization" { Start-KustomizationReconciliation $KUSTOMIZATION_STAGING $WithSource }
        "image-repository" { Start-ImageRepositoryReconciliation $IMAGE_REPO_BACKEND_STAGING }
        "image-policy" { Start-ImagePolicyReconciliation $IMAGE_POLICY_BACKEND_STAGING }
        "git-repository" { Start-GitRepositoryReconciliation $GIT_REPO_NAME }
        "all" {
            Start-GitRepositoryReconciliation $GIT_REPO_NAME
            Start-ImageRepositoryReconciliation $IMAGE_REPO_BACKEND_STAGING
            Start-ImagePolicyReconciliation $IMAGE_POLICY_BACKEND_STAGING
            Start-KustomizationReconciliation $KUSTOMIZATION_STAGING $WithSource
        }
    }
}

function Start-ProductionReconciliation {
    param([string]$Resource, [bool]$WithSource)
    Write-Host "`n🚀 PRODUCTION" -ForegroundColor Green
    switch ($Resource.ToLower()) {
        "kustomization" { Start-KustomizationReconciliation $KUSTOMIZATION_PRODUCTION $WithSource }
        "image-repository" { Start-ImageRepositoryReconciliation $IMAGE_REPO_BACKEND_PROD }
        "image-policy" { Start-ImagePolicyReconciliation $IMAGE_POLICY_BACKEND_PROD }
        "git-repository" { Start-GitRepositoryReconciliation $GIT_REPO_NAME }
        "all" {
            Start-GitRepositoryReconciliation $GIT_REPO_NAME
            Start-ImageRepositoryReconciliation $IMAGE_REPO_BACKEND_PROD
            Start-ImagePolicyReconciliation $IMAGE_POLICY_BACKEND_PROD
            Start-KustomizationReconciliation $KUSTOMIZATION_PRODUCTION $WithSource
        }
    }
}

function Main {
    if ($Help) { Show-Help; exit 0 }
    $environment = "all"
    if ($Staging) { $environment = "staging" }
    elseif ($Production) { $environment = "production" }
    $withSource = [bool]$WithSource

    Write-Host "🔄 Réconciliation FluxCD`n" -ForegroundColor Green
    Test-Prerequisites
    switch ($environment) {
        "staging" { Start-StagingReconciliation $Resource $withSource }
        "production" { Start-ProductionReconciliation $Resource $withSource }
        "all" {
            Start-StagingReconciliation $Resource $withSource
            Start-ProductionReconciliation $Resource $withSource
        }
    }
    Write-Host "`n✅ Réconciliation terminée" -ForegroundColor Green
    Write-Host "📊 Statut:" -ForegroundColor Yellow
    flux get all
}

Main
