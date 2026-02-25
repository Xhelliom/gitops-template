#!/bin/bash

# ========================================
# 🔄 Script de réconciliation FluxCD (template)
# ========================================
# Force la réconciliation des ressources FluxCD.
# Adapté au template : myapp-gitops, myapp-staging, myapp-production, myapp-backend-*.

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Noms des ressources (à adapter si tu as renommé le projet)
GIT_REPO_NAME="${GIT_REPO_NAME:-myapp-gitops}"
KUSTOMIZATION_STAGING="${KUSTOMIZATION_STAGING:-myapp-staging}"
KUSTOMIZATION_PRODUCTION="${KUSTOMIZATION_PRODUCTION:-myapp-production}"
IMAGE_REPO_BACKEND_STAGING="${IMAGE_REPO_BACKEND_STAGING:-myapp-backend-staging}"
IMAGE_REPO_BACKEND_PROD="${IMAGE_REPO_BACKEND_PROD:-myapp-backend}"
IMAGE_POLICY_BACKEND_STAGING="${IMAGE_POLICY_BACKEND_STAGING:-myapp-backend-staging}"
IMAGE_POLICY_BACKEND_PROD="${IMAGE_POLICY_BACKEND_PROD:-myapp-backend}"

show_help() {
    cat << EOF
Usage: $0 [OPTIONS] [RESOURCE]

Options:
    --staging              Réconcilier uniquement staging
    --production           Réconcilier uniquement production
    --all                  Réconcilier tous les environnements (défaut)
    --with-source          Synchroniser avec la source Git avant réconciliation
    --help                 Affiche cette aide

Ressources: kustomization | image-repository | image-policy | git-repository | all

Exemples:
    $0 --staging
    $0 --production --with-source
    $0 --all --with-source
EOF
}

check_prerequisites() {
    if ! command -v flux &> /dev/null; then
        echo -e "${RED}❌ Flux CLI n'est pas installé${NC}"
        exit 1
    fi
    if ! command -v kubectl &> /dev/null; then
        echo -e "${RED}❌ kubectl n'est pas installé${NC}"
        exit 1
    fi
}

reconcile_kustomization() {
    local name=$1
    local with_source=$2
    echo -e "${YELLOW}🔄 Kustomization: $name${NC}"
    if [ "$with_source" = "true" ]; then
        flux reconcile kustomization "$name" --with-source
    else
        flux reconcile kustomization "$name"
    fi
    echo -e "${GREEN}✅ $name${NC}"
}

reconcile_image_repository() {
    echo -e "${YELLOW}🔄 ImageRepository: $1${NC}"
    flux reconcile image repository "$1"
    echo -e "${GREEN}✅ $1${NC}"
}

reconcile_image_policy() {
    echo -e "${YELLOW}🔄 ImagePolicy: $1${NC}"
    flux reconcile image policy "$1"
    echo -e "${GREEN}✅ $1${NC}"
}

reconcile_git_repository() {
    echo -e "${YELLOW}🔄 GitRepository: $1${NC}"
    flux reconcile source git "$1"
    echo -e "${GREEN}✅ $1${NC}"
}

reconcile_staging() {
    local resource=$1
    local with_source=$2
    echo -e "\n${GREEN}🧪 STAGING${NC}"
    case $resource in
        kustomization|all)
            reconcile_kustomization "$KUSTOMIZATION_STAGING" "$with_source"
            ;;
        image-repository|all)
            reconcile_image_repository "$IMAGE_REPO_BACKEND_STAGING"
            ;;
        image-policy|all)
            reconcile_image_policy "$IMAGE_POLICY_BACKEND_STAGING"
            ;;
        git-repository|all)
            reconcile_git_repository "$GIT_REPO_NAME"
            ;;
    esac
}

reconcile_production() {
    local resource=$1
    local with_source=$2
    echo -e "\n${GREEN}🚀 PRODUCTION${NC}"
    case $resource in
        kustomization|all)
            reconcile_kustomization "$KUSTOMIZATION_PRODUCTION" "$with_source"
            ;;
        image-repository|all)
            reconcile_image_repository "$IMAGE_REPO_BACKEND_PROD"
            ;;
        image-policy|all)
            reconcile_image_policy "$IMAGE_POLICY_BACKEND_PROD"
            ;;
        git-repository|all)
            reconcile_git_repository "$GIT_REPO_NAME"
            ;;
    esac
}

ENVIRONMENT="all"
RESOURCE="all"
WITH_SOURCE="false"

while [[ $# -gt 0 ]]; do
    case $1 in
        --staging) ENVIRONMENT="staging"; shift ;;
        --production) ENVIRONMENT="production"; shift ;;
        --all) ENVIRONMENT="all"; shift ;;
        --with-source) WITH_SOURCE="true"; shift ;;
        --help) show_help; exit 0 ;;
        kustomization|image-repository|image-policy|git-repository|all)
            RESOURCE="$1"; shift
            ;;
        *)
            echo -e "${RED}❌ Option inconnue: $1${NC}"
            show_help
            exit 1
            ;;
    esac
done

main() {
    echo -e "${GREEN}🔄 Réconciliation FluxCD${NC}\n"
    check_prerequisites
    case $ENVIRONMENT in
        staging) reconcile_staging "$RESOURCE" "$WITH_SOURCE" ;;
        production) reconcile_production "$RESOURCE" "$WITH_SOURCE" ;;
        all)
            reconcile_staging "$RESOURCE" "$WITH_SOURCE"
            reconcile_production "$RESOURCE" "$WITH_SOURCE"
            ;;
    esac
    echo -e "\n${GREEN}✅ Réconciliation terminée${NC}"
    echo -e "${YELLOW}📊 Statut:${NC}"
    flux get all
}

main
