#!/bin/bash

# ========================================
# 🔧 Script d'installation et bootstrap FluxCD (template)
# ========================================
# Installe FluxCD sur le cluster et configure le bootstrap avec le dépôt Git
# contenant les configurations GitOps. À adapter : --owner, --repo, --branch, --path.

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

FLUX_NAMESPACE="flux-system"
GITHUB_OWNER="${GITHUB_OWNER:-}"
GITHUB_REPO="${GITHUB_REPO:-myapp}"
GITHUB_BRANCH="${GITHUB_BRANCH:-main}"
GITHUB_PATH="${GITHUB_PATH:-./gitops/infrastructure/flux-system}"
COMPONENTS_EXTRA="image-reflector-controller,image-automation-controller"

show_help() {
    cat << EOF
Usage: $0 [OPTIONS]

Options:
    --owner OWNER          Propriétaire/organisation GitHub (requis)
    --repo REPO            Nom du repository GitHub (défaut: myapp)
    --branch BRANCH        Branche Git (défaut: main)
    --path PATH            Chemin dans le repository (défaut: ./gitops/infrastructure/flux-system)
    --token TOKEN          Token GitHub (ou FLUX_GITHUB_TOKEN)
    --help                 Affiche cette aide

Composants installés:
    - source-controller, kustomize-controller, helm-controller, notification-controller
    - image-reflector-controller, image-automation-controller (extra)

Exemples:
    export FLUX_GITHUB_TOKEN=ghp_xxxxx
    $0 --owner mon-org --repo myapp

Variables d'environnement:
    FLUX_GITHUB_TOKEN      Token GitHub
    GITHUB_OWNER           Propriétaire (alternatif à --owner)
EOF
}

check_prerequisites() {
    echo -e "${YELLOW}🔍 Vérification des prérequis...${NC}"
    if ! command -v kubectl &> /dev/null; then
        echo -e "${RED}❌ kubectl n'est pas installé${NC}"
        exit 1
    fi
    if ! command -v flux &> /dev/null; then
        echo -e "${YELLOW}⚠️  Flux CLI n'est pas installé. Installation...${NC}"
        install_flux_cli
    fi
    if ! kubectl cluster-info &> /dev/null; then
        echo -e "${RED}❌ Impossible de se connecter au cluster Kubernetes${NC}"
        exit 1
    fi
    echo -e "${GREEN}✅ Prérequis vérifiés${NC}"
}

install_flux_cli() {
    echo -e "${YELLOW}📦 Installation du CLI Flux...${NC}"
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        curl -s https://fluxcd.io/install.sh | sudo bash
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        brew install fluxcd/tap/flux
    else
        echo -e "${RED}❌ Système non supporté. Installez Flux CLI manuellement.${NC}"
        exit 1
    fi
    echo -e "${GREEN}✅ Flux CLI installé${NC}"
}

install_flux() {
    echo -e "${YELLOW}🚀 Installation de FluxCD sur le cluster...${NC}"
    flux install --namespace=$FLUX_NAMESPACE
    echo -e "${GREEN}✅ FluxCD installé${NC}"
}

update_git_repository_file() {
    echo -e "${YELLOW}📝 Mise à jour du fichier git-repository.yaml (owner/branch)...${NC}"
    GIT_REPO_FILE="gitops/infrastructure/flux-system/git-repository.yaml"
    if [ ! -f "$GIT_REPO_FILE" ]; then
        echo -e "${YELLOW}⚠️  Fichier $GIT_REPO_FILE non trouvé (optionnel)${NC}"
        return
    fi
    if [ -z "$GITHUB_OWNER" ]; then
        return
    fi
    REPO_URL="https://github.com/$GITHUB_OWNER/$GITHUB_REPO"
    if [[ "$OSTYPE" == "darwin"* ]]; then
        sed -i '' "s|url: .*|url: $REPO_URL|g" "$GIT_REPO_FILE"
        sed -i '' "s|branch: .*|branch: $GITHUB_BRANCH|g" "$GIT_REPO_FILE"
    else
        sed -i "s|url: .*|url: $REPO_URL|g" "$GIT_REPO_FILE"
        sed -i "s|branch: .*|branch: $GITHUB_BRANCH|g" "$GIT_REPO_FILE"
    fi
    echo -e "${GREEN}✅ git-repository.yaml mis à jour (owner=$GITHUB_OWNER, branch=$GITHUB_BRANCH)${NC}"
}

bootstrap_flux() {
    echo -e "${YELLOW}🔧 Bootstrap de FluxCD avec GitHub...${NC}"
    if [ -z "$GITHUB_OWNER" ]; then
        echo -e "${RED}❌ GITHUB_OWNER non défini. Utilisez --owner ou GITHUB_OWNER${NC}"
        exit 1
    fi
    update_git_repository_file
    if [ -z "$GITHUB_TOKEN" ] && [ -z "$FLUX_GITHUB_TOKEN" ]; then
        echo -e "${YELLOW}⚠️  Aucun token GitHub. Utilisez --token ou FLUX_GITHUB_TOKEN (ou GitHub App)${NC}"
    fi
    echo -e "${YELLOW}📦 Composants extra: $COMPONENTS_EXTRA${NC}"
    BOOTSTRAP_CMD="flux bootstrap github \
        --owner=$GITHUB_OWNER \
        --repository=$GITHUB_REPO \
        --branch=$GITHUB_BRANCH \
        --path=$GITHUB_PATH \
        --namespace=$FLUX_NAMESPACE \
        --components-extra=$COMPONENTS_EXTRA"
    if [ -n "$GITHUB_TOKEN" ]; then
        BOOTSTRAP_CMD="$BOOTSTRAP_CMD --token=$GITHUB_TOKEN"
    elif [ -n "$FLUX_GITHUB_TOKEN" ]; then
        BOOTSTRAP_CMD="$BOOTSTRAP_CMD --token=$FLUX_GITHUB_TOKEN"
    fi
    eval $BOOTSTRAP_CMD
    echo -e "${GREEN}✅ Bootstrap FluxCD réussi${NC}"
}

verify_installation() {
    echo -e "${YELLOW}🔍 Vérification de l'installation...${NC}"
    kubectl wait --for=condition=ready pod -l app=source-controller -n $FLUX_NAMESPACE --timeout=5m
    kubectl wait --for=condition=ready pod -l app=kustomize-controller -n $FLUX_NAMESPACE --timeout=5m
    kubectl wait --for=condition=ready pod -l app=helm-controller -n $FLUX_NAMESPACE --timeout=5m
    kubectl wait --for=condition=ready pod -l app=image-automation-controller -n $FLUX_NAMESPACE --timeout=5m
    kubectl wait --for=condition=ready pod -l app=image-reflector-controller -n $FLUX_NAMESPACE --timeout=5m
    kubectl wait --for=condition=ready pod -l app=notification-controller -n $FLUX_NAMESPACE --timeout=5m
    echo -e "${GREEN}✅ Installation vérifiée${NC}"
    echo -e "\n${YELLOW}📊 Statut FluxCD:${NC}"
    flux get all
}

while [[ $# -gt 0 ]]; do
    case $1 in
        --owner) GITHUB_OWNER="$2"; shift 2 ;;
        --repo) GITHUB_REPO="$2"; shift 2 ;;
        --branch) GITHUB_BRANCH="$2"; shift 2 ;;
        --path) GITHUB_PATH="$2"; shift 2 ;;
        --token) GITHUB_TOKEN="$2"; shift 2 ;;
        --help) show_help; exit 0 ;;
        *)
            echo -e "${RED}❌ Option inconnue: $1${NC}"
            show_help
            exit 1
            ;;
    esac
done

main() {
    echo -e "${GREEN}🚀 Installation et configuration de FluxCD${NC}\n"
    check_prerequisites
    install_flux
    bootstrap_flux
    verify_installation
    echo -e "\n${GREEN}✅ Installation terminée.${NC}"
    echo -e "${YELLOW}📝 Prochaines étapes:${NC}"
    echo -e "   1. Créer le secret github-token pour le GitRepository applicatif (voir docs/FLUX_ARCHITECTURE.md)"
    echo -e "   2. Créer les secrets Kubernetes (scaleway-regcred, etc.) dans les namespaces"
    echo -e "   3. Vérifier: flux get image repository && flux get kustomizations"
}

main
