# 🚀 Guide d'installation et configuration FluxCD (template)

Ce guide explique comment installer et configurer FluxCD pour le déploiement GitOps sur Kubernetes, avec build & push Scaleway et mise à jour automatique des images.

## 📋 Table des matières

- [Vue d'ensemble](#vue-densemble)
- [Prérequis](#prérequis)
- [Installation](#installation)
- [Configuration](#configuration)
- [Workflow de déploiement](#workflow-de-déploiement)
- [Dépannage](#dépannage)
- [Commandes utiles](#commandes-utiles)

## Vue d'ensemble

FluxCD est un outil GitOps qui permet de :

- **Déployer automatiquement** les applications sur Kubernetes à partir des configurations Git
- **Mettre à jour automatiquement** les images Docker lorsqu'elles sont disponibles dans le registry
- **Maintenir la synchronisation** entre le dépôt Git et le cluster Kubernetes

### Architecture

```
GitHub Repository (gitops/)
  ↓
FluxCD (GitRepository)
  ↓
ImageRepository (scan registry Scaleway)
  ↓
ImagePolicy (sélection de tags)
  ↓
Kustomization (déploiement)
  ↓
Kubernetes Cluster (staging / production)
```

## Prérequis

### 1. Outils requis

- `kubectl` configuré et connecté au cluster Kubernetes
- `flux` CLI installé (voir [Installation du CLI](#installation-du-cli-flux))
- Accès en écriture au cluster Kubernetes
- Accès en lecture au dépôt GitHub

### 2. Secrets Kubernetes

À créer dans les namespaces (après installation de FluxCD) :

**Namespace `<PROJECT>-staging` (ex: myapp-staging) :**

- `<PROJECT>-staging-secrets` – secrets de l’application staging (DB, JWT, etc.)
- `scaleway-regcred` (ou équivalent) – credentials pour le registry Scaleway

**Namespace `<PROJECT>` (ex: myapp) :**

- `<PROJECT>-secrets` – secrets de l’application production
- `scaleway-regcred` – credentials pour le registry Scaleway

**Namespace `flux-system` :**

- `scaleway-regcred` – pour le scan des images (ImageRepository)
- `github-token` – pour le GitRepository applicatif (voir [FLUX_ARCHITECTURE.md](FLUX_ARCHITECTURE.md))

### 3. Configuration GitHub

- Dépôt GitHub avec les configurations GitOps dans `gitops/`
- Token GitHub (Personal Access Token ou GitHub App) pour l’authentification FluxCD
- Secret Kubernetes `github-token` dans `flux-system` pour le GitRepository `<PROJECT>-gitops`

## Installation

### Installation du CLI Flux

**Linux :**

```bash
curl -s https://fluxcd.io/install.sh | sudo bash
```

**macOS :**

```bash
brew install fluxcd/tap/flux
```

**Windows :**

```powershell
# Via Chocolatey
choco install flux

# Ou télécharger depuis https://github.com/fluxcd/flux2/releases
```

### Installation sur le cluster (script de bootstrap)

Utiliser les scripts fournis dans le template :

**Linux/Mac (bash) :**

```bash
# Avec Personal Access Token
export FLUX_GITHUB_TOKEN=ghp_xxxxx
./scripts/install-flux.sh --owner <GITHUB_OWNER> --repo myapp

# Avec token en paramètre
./scripts/install-flux.sh --owner <GITHUB_OWNER> --repo myapp --token ghp_xxxxx

# Options disponibles
./scripts/install-flux.sh --help
```

**Windows (PowerShell) :**

```powershell
$env:FLUX_GITHUB_TOKEN = "ghp_xxxxx"
.\scripts\install-flux.ps1 -Owner <GITHUB_OWNER> -Repo myapp

.\scripts\install-flux.ps1 -Help
```

**Paramètres :**

- `--owner` / `-Owner` : propriétaire ou organisation GitHub (requis)
- `--repo` / `-Repo` : nom du dépôt (défaut : myapp)
- `--branch` / `-Branch` : branche Git (défaut : main)
- `--path` / `-Path` : chemin dans le dépôt (défaut : ./gitops/infrastructure/flux-system)
- `--token` / `-Token` : token GitHub (ou variable `FLUX_GITHUB_TOKEN`)

Les scripts installent FluxCD puis exécutent le **bootstrap** avec les composants extra nécessaires pour les images :

- `image-reflector-controller` – scan du registry
- `image-automation-controller` – mise à jour automatique des manifests

### Installation manuelle

Si vous préférez installer sans script :

```bash
# 1. Installer FluxCD
flux install --namespace=flux-system

# 2. Bootstrap avec GitHub (remplacer OWNER, REPO, BRANCH)
flux bootstrap github \
  --owner=<GITHUB_OWNER> \
  --repository=myapp \
  --branch=main \
  --path=./gitops/infrastructure/flux-system \
  --namespace=flux-system \
  --components-extra=image-reflector-controller,image-automation-controller
```

> 💡 Le bootstrap crée un GitRepository `flux-system`. Le fichier `git-repository.yaml` du template définit un **second** GitRepository (ex: `myapp-gitops`) pour les applications ; il faut créer le secret `github-token` après le bootstrap. Voir [FLUX_ARCHITECTURE.md](FLUX_ARCHITECTURE.md).

## Configuration

### Structure GitOps (template)

```
gitops/
├── clusters/
│   ├── staging/
│   │   ├── kustomization.yaml
│   │   ├── deployments/, services/, statefulsets/, certificates/
│   └── production/
│       ├── kustomization.yaml
│       └── ...
└── infrastructure/
    ├── flux-system/
    │   ├── git-repository.yaml
    │   ├── image-repositories.yaml
    │   ├── image-policies.yaml
    │   └── kustomizations.yaml
    ├── cert-manager/
    ├── priority-classes/
    └── helm-releases/
```

### ImageRepository

Les ImageRepository scannent le registry Scaleway (ex: `myapp-backend-staging`, `myapp-backend` pour la production).

### ImagePolicy

- **Staging** : tag `staging` (et optionnellement `staging-YYYYMMDD-HHmmss`)
- **Production** : versions sémantiques `>= 1.0.0`

### Kustomization

- **Staging** : applique `gitops/clusters/staging/` sur le namespace de staging
- **Production** : applique `gitops/clusters/production/` sur le namespace de production

## Workflow de déploiement

### Staging (automatique)

1. Push sur `develop` → GitHub Actions build l’image avec tag `staging`
2. Image poussée vers Scaleway Registry
3. FluxCD détecte la nouvelle image (scan toutes les 5 min)
4. ImagePolicy valide le tag `staging`
5. Kustomization met à jour les deployments

### Production (automatique)

1. Création d’un tag (ex: `v1.0.0`) → GitHub Actions build avec tag sémantique
2. Image poussée vers Scaleway Registry
3. FluxCD détecte la nouvelle image
4. ImagePolicy valide la version sémantique
5. Kustomization met à jour les deployments

### Réconciliation manuelle

**Linux/Mac :**

```bash
./scripts/flux-reconcile.sh --staging
./scripts/flux-reconcile.sh --production
./scripts/flux-reconcile.sh --all --with-source
```

**Windows :**

```powershell
.\scripts\flux-reconcile.ps1 -Staging
.\scripts\flux-reconcile.ps1 -Production
.\scripts\flux-reconcile.ps1 -All -WithSource
```

## Dépannage

### Vérifier l’état de FluxCD

```bash
kubectl get pods -n flux-system
flux get all
flux get kustomizations
flux get image repository
flux get image policy
```

### Problèmes courants

#### Les pods FluxCD ne démarrent pas

```bash
kubectl logs -n flux-system -l app=source-controller
kubectl logs -n flux-system -l app=kustomize-controller
kubectl get events -n flux-system --sort-by='.lastTimestamp'
```

#### Les images ne sont pas détectées

```bash
flux reconcile image repository myapp-backend-staging
kubectl logs -n flux-system -l app=image-reflector-controller
kubectl get secret scaleway-regcred -n flux-system
```

#### Les deployments ne sont pas mis à jour

```bash
flux get image policy myapp-backend-staging
kubectl get deployment myapp-backend-staging -n myapp-staging -o yaml | grep imagepolicy
flux reconcile kustomization myapp-staging --with-source
```

#### Erreur d’authentification GitHub

```bash
flux get source git -n flux-system
kubectl logs -n flux-system -l app=source-controller | grep -i error

# Recréer le secret pour le GitRepository applicatif
flux create secret git github-token \
  --namespace=flux-system \
  --url=https://github.com/<OWNER>/<REPO> \
  --username=<USERNAME> \
  --password=<TOKEN>

flux reconcile source git myapp-gitops -n flux-system --with-source
```

## Commandes utiles

```bash
flux get all
flux get kustomizations
flux get image repository
flux get image policy
flux reconcile kustomization myapp-staging --with-source
flux reconcile image repository myapp-backend-staging
flux diff kustomization myapp-staging
flux suspend kustomization myapp-staging
flux resume kustomization myapp-staging
```

## Checklist de vérification

Avant de considérer l’installation comme complète :

- [ ] FluxCD installé et fonctionnel (`flux get all`)
- [ ] GitRepository créé et synchronisé
- [ ] ImageRepositories créés et qui scannent le registry
- [ ] ImagePolicies créées avec les bonnes stratégies
- [ ] Kustomizations créées et qui appliquent les configurations
- [ ] Secrets Kubernetes créés dans tous les namespaces
- [ ] Déploiements automatiques testés (build puis attente de la sync Flux)

---

**Références :** [Documentation FluxCD](https://fluxcd.io/docs/) | [FLUX_ARCHITECTURE.md](FLUX_ARCHITECTURE.md)
