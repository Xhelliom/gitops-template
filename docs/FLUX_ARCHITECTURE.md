# 🏗️ Architecture FluxCD – GitRepository et secrets (template)

Ce document explique l’architecture FluxCD dans le template : pourquoi il existe **deux GitRepository** avec **deux secrets** pour accéder au même dépôt GitHub.

## 📋 Table des matières

- [Vue d'ensemble](#vue-densemble)
- [Les deux GitRepository](#les-deux-gitrepository)
- [Pourquoi cette architecture ?](#pourquoi-cette-architecture)
- [Gestion des secrets](#gestion-des-secrets)
- [Workflow complet](#workflow-complet)
- [Dépannage](#dépannage)

## Vue d'ensemble

FluxCD utilise des **GitRepository** pour synchroniser les configurations depuis GitHub vers le cluster. Dans ce template, **deux GitRepository** pointent vers le même dépôt mais ont des rôles différents :

```
GitHub Repository (owner/myapp)
  ├── GitRepository "flux-system" (bootstrap)
  │   └── Secret: "flux-system"
  │   └── Rôle: Infrastructure FluxCD
  │
  └── GitRepository "myapp-gitops" (applicatif)
      └── Secret: "github-token"
      └── Rôle: Applications staging / production
```

## Les deux GitRepository

### 1. GitRepository `flux-system` (bootstrap)

**Créé par :** `flux bootstrap github` (automatiquement)

**Configuration :**

- **Nom :** `flux-system`
- **Namespace :** `flux-system`
- **Secret :** `flux-system` (créé lors du bootstrap)
- **Chemin Git :** `./gitops/infrastructure/flux-system`
- **URL :** `https://github.com/<owner>/<repo>`

**Rôle :**

- Installer et maintenir les composants FluxCD
- Synchroniser les configurations d’infrastructure FluxCD
- Gérer source-controller, kustomize-controller, etc.

**Création :**

```bash
flux bootstrap github \
  --owner=<OWNER> \
  --repository=myapp \
  --branch=main \
  --path=./gitops/infrastructure/flux-system \
  --namespace=flux-system \
  --components-extra=image-reflector-controller,image-automation-controller
```

Cette commande crée le GitRepository `flux-system`, le secret `flux-system` et les composants FluxCD.

### 2. GitRepository `myapp-gitops` (applicatif)

**Créé par :** fichier YAML dans le dépôt (`gitops/infrastructure/flux-system/git-repository.yaml`)

**Configuration :**

- **Nom :** `myapp-gitops` (à adapter au nom du projet)
- **Namespace :** `flux-system`
- **Secret :** `github-token` (à créer manuellement après le bootstrap)
- **URL :** même dépôt GitHub que le bootstrap

**Rôle :**

- Source pour les Kustomizations applicatives (`myapp-staging`, `myapp-production`)
- Synchroniser les configurations des applications (deployments, services, etc.)
- Permettre le déploiement automatique des applications

**Exemple de configuration :**

```yaml
apiVersion: source.toolkit.fluxcd.io/v1
kind: GitRepository
metadata:
  name: myapp-gitops
  namespace: flux-system
spec:
  interval: 5m
  url: https://github.com/<owner>/<repo>
  ref:
    branch: main
  secretRef:
    name: github-token
```

**Utilisé par :**

- Kustomization `myapp-staging` → déploie `gitops/clusters/staging/`
- Kustomization `myapp-production` → déploie `gitops/clusters/production/`

## Pourquoi cette architecture ?

### 1. Séparation des responsabilités

| GitRepository   | Responsabilité        | Impact en cas de problème        |
|-----------------|----------------------|-----------------------------------|
| `flux-system`   | Infrastructure FluxCD | FluxCD ne peut plus se mettre à jour |
| `myapp-gitops`  | Applications métier  | Les apps ne se déploient plus      |

Cela permet de maintenir les applications même si le bootstrap a un problème, et de faire évoluer FluxCD indépendamment.

### 2. Gestion des secrets indépendante

- **Rotation** : renouveler le secret de `myapp-gitops` sans toucher au bootstrap
- **Sécurité** : un secret compromis n’impacte pas l’autre
- **Permissions** : tokens différents possibles (ex: bootstrap avec droits admin, applicatif en lecture seule)

### 3. Alignement avec les bonnes pratiques GitOps

- Bootstrap : un seul GitRepository pour l’infrastructure FluxCD
- Applications : un GitRepository dédié pour le métier
- Isolation des couches

## Gestion des secrets

### Récapitulatif

| GitRepository   | Secret Kubernetes | Créé par           | Usage                          |
|-----------------|-------------------|--------------------|--------------------------------|
| `flux-system`   | `flux-system`     | Bootstrap          | `token: <GITHUB_TOKEN>`       |
| `myapp-gitops`  | `github-token`    | Manuel (à créer)   | `username` + `password` (token) |

### Créer le secret `github-token`

À faire **après** le bootstrap :

**Via flux CLI :**

```bash
flux create secret git github-token \
  --namespace=flux-system \
  --url=https://github.com/<owner>/<repo> \
  --username=<USERNAME> \
  --password=<GITHUB_TOKEN>
```

**Via kubectl :**

```bash
kubectl create secret generic github-token \
  --namespace=flux-system \
  --from-literal=username=<USERNAME> \
  --from-literal=password=<GITHUB_TOKEN>
```

### Permissions GitHub

Les tokens doivent avoir au moins :

- **Contents** : Read (et Write pour le bootstrap si deploy keys)
- **Metadata** : Read-only

Le token de bootstrap peut nécessiter **Administration: Read and write** pour la création des deploy keys.

## Workflow complet

### 1. Installation (bootstrap)

```bash
flux install --namespace=flux-system
flux bootstrap github \
  --owner=<OWNER> \
  --repository=myapp \
  --branch=main \
  --path=./gitops/infrastructure/flux-system \
  --namespace=flux-system \
  --token=<GITHUB_TOKEN>
```

### 2. Configuration applicative

```bash
# Créer le secret pour myapp-gitops
flux create secret git github-token \
  --namespace=flux-system \
  --url=https://github.com/<owner>/myapp \
  --username=<USERNAME> \
  --password=<GITHUB_TOKEN>

# Vérifier
flux get sources git -n flux-system
# Attendu : flux-system et myapp-gitops tous deux Ready
```

### 3. Flux de synchronisation

```
GitHub (owner/myapp)
       │                    │
       ▼                    ▼
GitRepository           GitRepository
"flux-system"           "myapp-gitops"
       │                    │
       ▼                    ▼
Infrastructure           Applications
FluxCD                   myapp-staging / myapp-production
```

## Dépannage

### Vérifier les GitRepository

```bash
flux get sources git -n flux-system
kubectl get gitrepository -n flux-system -o yaml
kubectl get gitrepository -n flux-system -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.secretRef.name}{"\n"}{end}'
```

### GitRepository `myapp-gitops` en erreur "authentication required"

```bash
kubectl get secret github-token -n flux-system
# Si absent ou invalide :
flux create secret git github-token \
  --namespace=flux-system \
  --url=https://github.com/<owner>/<repo> \
  --username=<USERNAME> \
  --password=<NOUVEAU_TOKEN>
flux reconcile source git myapp-gitops -n flux-system
```

### GitRepository `flux-system` en erreur

```bash
# Mise à jour du secret (format attendu par le bootstrap)
kubectl create secret generic flux-system \
  --namespace=flux-system \
  --from-literal=token=<NOUVEAU_TOKEN> \
  --dry-run=client -o yaml | kubectl apply -f -
flux reconcile source git flux-system -n flux-system
```

### Les Kustomizations ne se synchronisent pas

```bash
flux get sources git myapp-gitops -n flux-system
kubectl logs -n flux-system -l app=source-controller --tail=50
kubectl get kustomization -n flux-system -o yaml | grep -A2 sourceRef
```

## Checklist

- [ ] GitRepository `flux-system` créé et Ready
- [ ] Secret `flux-system` existe
- [ ] GitRepository `myapp-gitops` créé et Ready
- [ ] Secret `github-token` existe
- [ ] Les Kustomizations référencent `myapp-gitops`
- [ ] Aucune erreur d’authentification dans les logs du source-controller

---

**Voir aussi :** [FLUXCD_SETUP.md](FLUXCD_SETUP.md) – installation et utilisation au quotidien.
