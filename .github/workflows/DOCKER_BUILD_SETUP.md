# 🐳 Configuration du build Docker (template)

Ce document décrit comment configurer les workflows GitHub Actions pour le **build et push** des images Docker vers le **Scaleway Container Registry**.

## 📋 Vue d'ensemble

| Workflow | Fichier | Déclencheur | Tag image |
|----------|---------|-------------|-----------|
| Staging | `docker-build-staging.yml` | Push sur `develop` | `staging` (+ timestamp) |
| Production | `docker-build-production.yml` | Push d’un tag `v*.*.*` ou `*.*.*` | Version sémantique (ex: `1.0.0`) |

Le template ne build qu’**une image backend**. Tu peux dupliquer les steps pour frontend/admin en t’inspirant des mêmes fichiers.

## 🔐 Secrets GitHub obligatoires

À configurer dans **Settings → Secrets and variables → Actions** :

| Secret | Description | Exemple |
|--------|-------------|---------|
| `SCW_SECRET_KEY` | Clé secrète de l’API Scaleway (Secret Key) | Créée dans IAM → Access Keys |
| `CONTAINER_REGISTRY_ENDPOINT` | Endpoint du registry **sans** namespace | `rg.fr-par.scw.cloud` |

### Création de l’API Key Scaleway

1. Console Scaleway → **IAM** → **Access Keys**
2. Créer une clé avec au moins : `containers:read`, `containers:write`
3. Copier uniquement le **Secret Key** (pas l’Access Key) dans le secret `SCW_SECRET_KEY`

### Endpoint du registry

- **Container Registry** → ton namespace → l’endpoint est du type `rg.fr-par.scw.cloud`
- Ne pas inclure le namespace dans `CONTAINER_REGISTRY_ENDPOINT` ; le namespace est dans les variables du workflow (`REGISTRY`).

Référence : [Scaleway – Container Registry avec GitHub Actions](https://www.scaleway.com/en/docs/tutorials/use-container-registry-github-actions/).

## ⚙️ Variables à adapter dans les workflows

En tête des fichiers `.yml` :

| Variable | Description | Exemple |
|----------|-------------|---------|
| `REGISTRY` | Registry + namespace Scaleway | `rg.fr-par.scw.cloud/my-namespace` |
| `IMAGE_NAME` | Préfixe des images | `myapp` → images `myapp-backend:staging` |

Tu peux aussi définir ces valeurs en **Variables** du dépôt (Settings → Variables) et les référencer en `vars.REGISTRY` si tu préfères ne pas les mettre dans le YAML.

## 📁 Structure attendue du projet

Les workflows supposent par défaut :

- **Contexte Docker** : racine du dépôt (`.`)
- **Dockerfile backend** : `./docker/backend/Dockerfile`

Si ta structure est différente, modifie les champs `context` et `file` dans les steps `Build and push Backend image`.

## 🚀 Utilisation après copie du template

1. Copier le contenu de `gitops-template/.github/` vers la **racine** de ton dépôt (dossier `.github/` à la racine).
2. Renseigner les secrets `SCW_SECRET_KEY` et `CONTAINER_REGISTRY_ENDPOINT`.
3. Adapter `REGISTRY` et `IMAGE_NAME` dans les deux workflows.
4. Vérifier le chemin du Dockerfile (`file: ./docker/backend/Dockerfile` ou équivalent).
5. **Staging** : push sur `develop` → build et push avec le tag `staging`.
6. **Production** : créer un tag (ex: `v1.0.0`) → build et push avec le tag `1.0.0`.

## 🔗 Cohérence avec le template GitOps

- Les **ImageRepository** et **ImagePolicy** FluxCD dans `gitops-template/infrastructure/flux-system/` attendent une image du type :  
  `__BACKEND_IMAGE_REPOSITORY__` = `$REGISTRY/$IMAGE_NAME-backend`  
  (ex: `rg.fr-par.scw.cloud/my-namespace/myapp-backend`).
- En staging, Flux suit le tag `staging` (et éventuellement `staging-YYYYMMDD-HHmmss`).
- En production, Flux utilise une policy sémantique `>= 1.0.0` ; les tags créés par le workflow production sont compatibles.

## 🔧 Dépannage

- **"authentication required"** : vérifier `SCW_SECRET_KEY` (Secret Key, pas Access Key) et `CONTAINER_REGISTRY_ENDPOINT` (sans namespace).
- **Build failed** : vérifier que le Dockerfile existe au chemin indiqué et que le contexte (fichiers nécessaires) est correct.
- **Images non poussées** : vérifier les permissions de l’API Key (`containers:write`).

Test manuel de connexion au registry :

```bash
echo "$SCW_SECRET_KEY" | docker login rg.fr-par.scw.cloud -u nologin --password-stdin
```
