# Reuso do Dev Container em outros projetos (Modelo A: 1 imagem → N projetos)

A imagem é o artefato compartilhado (estilo sbx). Cada projeto tem um `devcontainer.json`
mínimo apontando pra ela; cada projeto vira um container isolado, com volumes próprios.

## 1. Publicar a imagem (uma vez — e a cada atualização do template)

A imagem publicada é a "magra": base + Postgres + dev tools + `github-mcp-server` +
scripts embutidos. As *features* (node, github-cli) NÃO vão na imagem — são aplicadas
pelo `devcontainer.json` consumidor.

```bash
# login no GHCR (uma vez). PAT classic com escopo write:packages:
echo $GHCR_PAT | docker login ghcr.io -u thiagocarmona --password-stdin

# build + push (owner default = thiagocarmona; override com GHCR_OWNER=...)
bash .devcontainer/publish-image.sh
```

Depois, torne o package **público** em `github.com/users/thiagocarmona/packages`
(ou distribua um PAT `read:packages` aos consumidores).

> Atualizou o `Dockerfile`/scripts? Rode `publish-image.sh` de novo. Os projetos pegam a
> nova versão no próximo "Rebuild Container" (ou `devcontainer up`).

## 2. Usar num projeto novo

No repo alvo, crie `.devcontainer/devcontainer.json` copiando
[`devcontainer.consumer.example.json`](./devcontainer.consumer.example.json) (já vem com
`ghcr.io/thiagocarmona/...` e os volumes por-projeto via `${localWorkspaceFolderBasename}`).
Depois: VS Code → **Reopen in Container** (ou `devcontainer up --workspace-folder .`).

O `postCreate` instala o Claude Code, registra os MCPs e pré-aceita o trust; o `postStart`
sobe o Postgres (com init-if-empty no volume). O `/remote-control` funciona (Docker puro,
sem MITM) desde que o `~/.claude/.credentials.json` do host exista (é montado).

## 3. Isolamento por projeto

Cada projeto ganha volumes próprios (`<projeto>-pgdata`, `<projeto>-claude`), então o
Postgres e o estado do Claude NÃO são compartilhados entre projetos. Para zerar um
projeto: `docker volume rm <projeto>-pgdata <projeto>-claude`.

## 4. Pré-requisitos no host consumidor
- Docker Desktop.
- `~/.claude/.credentials.json` existente (login do Claude Code no host) — é o que dá o
  token standalone montado no container.
- Acesso ao package no ghcr (público, ou `docker login ghcr.io` com `read:packages`).

> Multi-arch: o `Dockerfile` baixa `github-mcp-server_Linux_x86_64` (amd64). Para arm64
> (Apple Silicon) seria preciso parametrizar a arquitetura e usar `docker buildx --platform`.
