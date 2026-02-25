## 🧩 Template GitOps Kubernetes

Ce dossier contient un **template générique** basé sur un dossier `gitops` existant, mais rendu **réutilisable** pour d'autres projets.

Tu peux copier tel quel le dossier `gitops-template/` dans un autre dépôt, puis remplacer les **placeholders** pour l'adapter à ton projet.

---

### 🏗 Structure du template

```text
gitops-template/
├── README.md
├── docs/
│   ├── FLUXCD_SETUP.md                 # Installation FluxCD et bootstrap
│   └── FLUX_ARCHITECTURE.md             # Architecture (GitRepository, secrets)
├── scripts/
│   ├── install-flux.sh                 # Bootstrap FluxCD (Linux/Mac)
│   ├── install-flux.ps1                # Bootstrap FluxCD (Windows)
│   ├── flux-reconcile.sh               # Réconciliation manuelle (Linux/Mac)
│   └── flux-reconcile.ps1              # Réconciliation manuelle (Windows)
├── .github/
│   └── workflows/
│       ├── docker-build-staging.yml    # Build & push vers Scaleway (staging)
│       ├── docker-build-production.yml # Build & push sur tag release (prod)
│       └── DOCKER_BUILD_SETUP.md       # Configuration des secrets et variables
├── infrastructure/
│   ├── flux-system/
│   ├── cert-manager/                   # ClusterIssuer Let's Encrypt
│   ├── priority-classes/               # PriorityClass staging/prod/infra
│   └── helm-releases/                  # Traefik, cert-manager, Prometheus
└── clusters/
    ├── staging/
    │   ├── deployments/, services/, statefulsets/
    │   └── certificates/               # Exemple Certificate cert-manager
    └── production/
        ├── deployments/, services/, statefulsets/
        └── certificates/
```

Ce template couvre :

- **FluxCD** (GitRepository + Kustomization + image automation)
- Un **backend** (ex: API Node.js) en staging & production
- Une base de données **PostgreSQL** managée via StatefulSet

Tu peux ensuite **dupliquer** les manifests `backend-*` pour d'autres services (`admin`, `frontend`, etc.).

- **GitHub Actions** : build et push des images Docker vers le **Scaleway Container Registry** (staging sur `develop`, production sur tag `v*.*.*`).

---

### 🔧 Placeholders à remplacer

Dans tous les fichiers, remplace les valeurs suivantes :

- `__PROJECT_NAME__` : nom humain du projet (ex: `MyApp`)
- `__PROJECT_SLUG__` : slug technique (ex: `my-app`)
- `__GIT_REPO_URL__` : URL du dépôt Git contenant ce dossier (ex: `https://github.com/mon-org/mon-repo`)
- `__BACKEND_IMAGE_REPOSITORY__` : repo d'image Docker du backend (ex: `rg.fr-par.scw.cloud/namespace/my-app/backend`)
- `__DB_STORAGE_CLASS__` : StorageClass Kubernetes pour PostgreSQL (ex: `scw-bssd-retain`)
- `__STAGING_NAMESPACE__` : namespace staging (par défaut `__PROJECT_SLUG__-staging`)
- `__PRODUCTION_NAMESPACE__` : namespace production (par défaut `__PROJECT_SLUG__`)
- `__LETSENCRYPT_EMAIL__` : email pour les ClusterIssuer Let's Encrypt (cert-manager)

Tu peux également adapter :

- Les **variables d'environnement** du backend (DB, providers, secrets…)
- Les **tailles de ressources** CPU/mémoire
- La taille du **volume** PostgreSQL

---

### 🚀 Utilisation dans un nouveau projet

1. **Copier le dossier GitOps**

   Copie le contenu **hors** `.github` dans ton dépôt sous un dossier `gitops/` :

   ```bash
   mkdir -p gitops
   cp -r gitops-template/infrastructure gitops-template/clusters gitops/
   ```

2. **Copier les GitHub Actions**

   Copie le dossier `.github` à la **racine** du dépôt :

   ```bash
   cp -r gitops-template/.github .
   ```

   Puis configure les **secrets** GitHub (`SCW_SECRET_KEY`, `CONTAINER_REGISTRY_ENDPOINT`) et les variables **REGISTRY** / **IMAGE_NAME**. Voir [.github/workflows/DOCKER_BUILD_SETUP.md](.github/workflows/DOCKER_BUILD_SETUP.md).

3. **Copier la doc et les scripts FluxCD** (optionnel mais recommandé)

   Pour avoir le guide d’installation et les scripts de bootstrap à la racine du dépôt :

   ```bash
   cp -r gitops-template/docs .
   cp -r gitops-template/scripts .
   ```

   Les scripts `install-flux.sh` / `install-flux.ps1` et `flux-reconcile.sh` / `flux-reconcile.ps1` s’exécutent depuis la racine (où se trouve le dossier `gitops/`).

4. **Remplacer les placeholders**

   Dans le nouveau projet, fais un remplacement global :

   - `__PROJECT_NAME__` → nom du projet
   - `__PROJECT_SLUG__` → slug du projet
   - `__GIT_REPO_URL__` → URL Git du nouveau repo

5. **Adapter les images & namespaces**

   - Mets à jour `__BACKEND_IMAGE_REPOSITORY__` dans `image-repositories.yaml`
   - Vérifie les namespaces : `__STAGING_NAMESPACE__`, `__PRODUCTION_NAMESPACE__`

6. **Créer les namespaces et secrets**

   Crée manuellement les namespaces et secrets (mot de passe DB, JWT, etc.) :

   ```bash
   kubectl create namespace __STAGING_NAMESPACE__
   kubectl create namespace __PRODUCTION_NAMESPACE__
   ```

   Puis crée les secrets nécessaires (exemple générique) :

   ```bash
   kubectl create secret generic __PROJECT_SLUG__-staging-secrets \
     -n __STAGING_NAMESPACE__ \
     --from-literal=db-user=app \
     --from-literal=db-password=super-secret
   ```

7. **Installer FluxCD et faire le bootstrap**

   - Installe le CLI Flux : voir [docs/FLUXCD_SETUP.md](docs/FLUXCD_SETUP.md#installation-du-cli-flux)
   - Depuis la racine du dépôt (où se trouve le dossier `gitops/`) :

   **Linux/Mac :**
   ```bash
   cp -r gitops-template/scripts .
   export FLUX_GITHUB_TOKEN=ghp_xxxxx
   ./scripts/install-flux.sh --owner <GITHUB_OWNER> --repo <REPO> --branch main
   ```

   **Windows (PowerShell) :**
   ```powershell
   Copy-Item -Recurse gitops-template\scripts scripts
   $env:FLUX_GITHUB_TOKEN = "ghp_xxxxx"
   .\scripts\install-flux.ps1 -Owner <GITHUB_OWNER> -Repo <REPO> -Branch main
   ```

   - Après le bootstrap, crée le secret `github-token` pour le GitRepository applicatif : voir [docs/FLUX_ARCHITECTURE.md](docs/FLUX_ARCHITECTURE.md#créer-le-secret-github-token)
   - Pour forcer une réconciliation : `./scripts/flux-reconcile.sh --all --with-source` (ou `.ps1` sous Windows)

---

### 📚 Documentation FluxCD

- **[docs/FLUXCD_SETUP.md](docs/FLUXCD_SETUP.md)** : installation du CLI, bootstrap, prérequis, dépannage, commandes utiles.
- **[docs/FLUX_ARCHITECTURE.md](docs/FLUX_ARCHITECTURE.md)** : les deux GitRepository (flux-system vs applicatif), gestion des secrets, checklist.

---

### 📌 Notes

- Ce template est volontairement **minimal** pour être facilement réutilisable.
- Il est inspiré d’une structure GitOps de projet réel (dossier `gitops/`), mais généralisé pour être indépendant d’un projet spécifique.
- Tu peux t’en servir comme **base** et rajouter :
  - d’autres services (admin, frontend…)
  - des Certificates, Ingress, HelmReleases (Traefik, cert-manager, Prometheus…)

