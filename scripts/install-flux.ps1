# ========================================
# 🔧 Script d'installation et bootstrap FluxCD (template)
# ========================================
# Installe FluxCD sur le cluster et configure le bootstrap avec le dépôt Git.
# À adapter : -Owner, -Repo, -Branch, -Path.

param(
    [string]$Owner = "",
    [string]$Repo = "myapp",
    [string]$Branch = "main",
    [string]$Path = "./gitops/infrastructure/flux-system",
    [string]$Token = "",
    [switch]$Help
)

function Show-Help {
    Write-Host @"
Usage: .\install-flux.ps1 [OPTIONS]

Options:
    -Owner OWNER          Propriétaire/organisation GitHub (requis)
    -Repo REPO            Nom du repository GitHub (défaut: myapp)
    -Branch BRANCH        Branche Git (défaut: main)
    -Path PATH            Chemin dans le repository (défaut: ./gitops/infrastructure/flux-system)
    -Token TOKEN          Token GitHub (ou FLUX_GITHUB_TOKEN)
    -Help                 Affiche cette aide

Composants installés:
    - source-controller, kustomize-controller, helm-controller, notification-controller
    - image-reflector-controller, image-automation-controller (extra)

Exemples:
    `$env:FLUX_GITHUB_TOKEN = "ghp_xxxxx"
    .\install-flux.ps1 -Owner mon-org -Repo myapp
"@
}

function Test-Prerequisites {
    Write-Host "🔍 Vérification des prérequis..." -ForegroundColor Yellow
    if (-not (Get-Command kubectl -ErrorAction SilentlyContinue)) {
        Write-Host "❌ kubectl n'est pas installé" -ForegroundColor Red
        exit 1
    }
    if (-not (Get-Command flux -ErrorAction SilentlyContinue)) {
        Write-Host "⚠️  Flux CLI non installé. Installez-le (choco install flux ou https://github.com/fluxcd/flux2/releases)" -ForegroundColor Yellow
        exit 1
    }
    try { kubectl cluster-info | Out-Null }
    catch {
        Write-Host "❌ Impossible de se connecter au cluster Kubernetes" -ForegroundColor Red
        exit 1
    }
    Write-Host "✅ Prérequis vérifiés" -ForegroundColor Green
}

function Install-Flux {
    Write-Host "🚀 Installation de FluxCD sur le cluster..." -ForegroundColor Yellow
    flux install --namespace=flux-system
    if ($LASTEXITCODE -ne 0) { Write-Host "❌ Erreur installation FluxCD" -ForegroundColor Red; exit 1 }
    Write-Host "✅ FluxCD installé" -ForegroundColor Green
}

function Update-GitRepositoryFile {
    Write-Host "📝 Mise à jour du fichier git-repository.yaml..." -ForegroundColor Yellow
    $gitRepoFile = "gitops/infrastructure/flux-system/git-repository.yaml"
    if (-not (Test-Path $gitRepoFile)) {
        Write-Host "⚠️  Fichier $gitRepoFile non trouvé (optionnel)" -ForegroundColor Yellow
        return
    }
    if ([string]::IsNullOrEmpty($Owner)) { return }
    $repoUrl = "https://github.com/$Owner/$Repo"
    $content = Get-Content $gitRepoFile -Raw
    $content = $content -replace 'url: .*', "url: $repoUrl"
    $content = $content -replace 'branch: .*', "branch: $Branch"
    Set-Content -Path $gitRepoFile -Value $content -NoNewline
    Write-Host "✅ git-repository.yaml mis à jour (owner=$Owner, branch=$Branch)" -ForegroundColor Green
}

function Start-FluxBootstrap {
    Write-Host "🔧 Bootstrap de FluxCD avec GitHub..." -ForegroundColor Yellow
    if ([string]::IsNullOrEmpty($Owner)) { $Owner = $env:GITHUB_OWNER }
    if ([string]::IsNullOrEmpty($Owner)) {
        Write-Host "❌ Owner non défini. Utilisez -Owner ou GITHUB_OWNER" -ForegroundColor Red
        exit 1
    }
    Update-GitRepositoryFile
    if ([string]::IsNullOrEmpty($Token)) { $Token = $env:FLUX_GITHUB_TOKEN }
    if ([string]::IsNullOrEmpty($Token)) {
        Write-Host "⚠️  Aucun token. Utilisez -Token ou FLUX_GITHUB_TOKEN" -ForegroundColor Yellow
    }
    $componentsExtra = "image-reflector-controller,image-automation-controller"
    $cmd = "flux bootstrap github --owner=$Owner --repository=$Repo --branch=$Branch --path=$Path --namespace=flux-system --components-extra=$componentsExtra"
    if (-not [string]::IsNullOrEmpty($Token)) { $cmd += " --token=$Token" }
    Invoke-Expression $cmd
    if ($LASTEXITCODE -ne 0) { Write-Host "❌ Erreur bootstrap" -ForegroundColor Red; exit 1 }
    Write-Host "✅ Bootstrap FluxCD réussi" -ForegroundColor Green
}

function Test-Installation {
    Write-Host "🔍 Vérification de l'installation..." -ForegroundColor Yellow
    kubectl wait --for=condition=ready pod -l app=source-controller -n flux-system --timeout=5m
    kubectl wait --for=condition=ready pod -l app=kustomize-controller -n flux-system --timeout=5m
    kubectl wait --for=condition=ready pod -l app=helm-controller -n flux-system --timeout=5m
    kubectl wait --for=condition=ready pod -l app=image-automation-controller -n flux-system --timeout=5m
    kubectl wait --for=condition=ready pod -l app=image-reflector-controller -n flux-system --timeout=5m
    kubectl wait --for=condition=ready pod -l app=notification-controller -n flux-system --timeout=5m
    Write-Host "✅ Installation vérifiée" -ForegroundColor Green
    Write-Host "`n📊 Statut FluxCD:" -ForegroundColor Yellow
    flux get all
}

function Main {
    if ($Help) { Show-Help; exit 0 }
    Write-Host "🚀 Installation et configuration de FluxCD`n" -ForegroundColor Green
    Test-Prerequisites
    Install-Flux
    Start-FluxBootstrap
    Test-Installation
    Write-Host "`n✅ Installation terminée." -ForegroundColor Green
    Write-Host "📝 Prochaines étapes:" -ForegroundColor Yellow
    Write-Host "   1. Créer le secret github-token (voir docs/FLUX_ARCHITECTURE.md)"
    Write-Host "   2. Créer les secrets Kubernetes (scaleway-regcred, etc.)"
    Write-Host "   3. Vérifier: flux get image repository ; flux get kustomizations"
}

Main
