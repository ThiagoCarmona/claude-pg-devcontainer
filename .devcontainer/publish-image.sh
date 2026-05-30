#!/usr/bin/env bash
# Builda e publica a imagem do dev container no GHCR — modelo sbx "1 imagem -> N projetos".
# O usuário roda o login + este script (o assistente é bloqueado de executar push/instaladores).
#
# Login (uma vez):
#   echo $GHCR_PAT | docker login ghcr.io -u <owner> --password-stdin   (PAT classic, escopo write:packages)
# Uso:
#   GHCR_OWNER=<seu-usuario> bash .devcontainer/publish-image.sh
#
# O contexto de build é a RAIZ do repo (o Dockerfile faz COPY de start-postgres.sh e
# bootstrap-mcps.sh da raiz, além dos scripts de .devcontainer/). Os 4 scripts ficam
# embutidos na imagem -> consumidores usam só `"image": ...` sem arquivos locais.
set -euo pipefail

# ghcr exige owner em MINÚSCULAS. Override com GHCR_OWNER=... se for outra conta/org.
OWNER="${GHCR_OWNER:-thiagocarmona}"
IMAGE="ghcr.io/${OWNER}/claude-pg-devcontainer"
DATE_TAG="$(date +%Y-%m-%d)"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "==> Build ${IMAGE}:${DATE_TAG} (context=${REPO_ROOT})"
docker build \
  -f "${REPO_ROOT}/.devcontainer/Dockerfile" \
  -t "${IMAGE}:latest" \
  -t "${IMAGE}:${DATE_TAG}" \
  "${REPO_ROOT}"

echo "==> Push (precisa de 'docker login ghcr.io' feito)"
docker push "${IMAGE}:latest"
docker push "${IMAGE}:${DATE_TAG}"

echo "==> OK. Consumidores usam:  \"image\": \"${IMAGE}:latest\"  (ver devcontainer.consumer.example.json)"
echo "    Torne o package público em github.com/users/${OWNER}/packages, ou dê PAT read:packages aos consumidores."
