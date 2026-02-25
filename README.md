## 🧩 Template GitOps Kubernetes

Ce dossier contient un **template générique** basé sur un dossier `gitops` existant, mais rendu **réutilisable** pour d'autres projets.

Tu peux copier tel quel le dossier `gitops-template/` dans un autre dépôt, puis remplacer les **placeholders** pour l'adapter à ton projet.

---

### 🏗 Structure du template

```text
gitops-template/
├── README.md
├── infrastructure/
│   └── flux-system/
│       ├── git-repository.yaml
│       ├── image-repositories.yaml
│       ├── image-policies.yaml
│       ├── kustomizations.yaml
│       └── kustomization.yaml
└── clusters/
    ├── staging/
    │   ├── kustomization.yaml
    │   ├── deployments/
    │   │   └── backend-deployment.yaml
    │   ├── services/
    │   │   ├── backend-service.yaml
    │   │   └── db-service.yaml
    │   └── statefulsets/
    │       └── db-statefulset.yaml
    └── production/
        ├── kustomization.yaml
        ├── deployments/
        │   └── backend-deployment.yaml
        ├── services/
        │   ├── backend-service.yaml
        │   └── db-service.yaml
        └── statefulsets/
            └── db-statefulset.yaml
```

Ce template couvre :

- **FluxCD** (GitRepository + Kustomization + image automation)
- Un **backend** (ex: API Node.js) en staging & production
- Une base de données **PostgreSQL** managée via StatefulSet

Tu peux ensuite **dupliquer** les manifests `backend-*` pour d'autres services (`admin`, `frontend`, etc.).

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

Tu peux également adapter :

- Les **variables d'environnement** du backend (DB, providers, secrets…)
- Les **tailles de ressources** CPU/mémoire
- La taille du **volume** PostgreSQL

---

### 🚀 Utilisation dans un nouveau projet

1. **Copier le dossier**

   Copie `gitops-template/` dans ton nouveau dépôt et renomme-le en `gitops/` :

   ```bash
   cp -r gitops-template gitops
   ```

2. **Remplacer les placeholders**

   Dans le nouveau projet, fais un remplacement global :

   - `__PROJECT_NAME__` → nom du projet
   - `__PROJECT_SLUG__` → slug du projet
   - `__GIT_REPO_URL__` → URL Git du nouveau repo

3. **Adapter les images & namespaces**

   - Mets à jour `__BACKEND_IMAGE_REPOSITORY__` dans `image-repositories.yaml`
   - Vérifie les namespaces : `__STAGING_NAMESPACE__`, `__PRODUCTION_NAMESPACE__`

4. **Créer les namespaces et secrets**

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

5. **Branch & bootstrap FluxCD**

   - Vérifie la branche Git dans `infrastructure/flux-system/git-repository.yaml`
   - Suis la doc FluxCD officielle pour le bootstrap du cluster

---

### 📌 Notes

- Ce template est volontairement **minimal** pour être facilement réutilisable.
- Il est inspiré d’une structure GitOps de projet réel (dossier `gitops/`), mais généralisé pour être indépendant d’un projet spécifique.
- Tu peux t’en servir comme **base** et rajouter :
  - d’autres services (admin, frontend…)
  - des Certificates, Ingress, HelmReleases (Traefik, cert-manager, Prometheus…)

