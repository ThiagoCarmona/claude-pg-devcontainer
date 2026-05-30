# claude-pg-devcontainer

Dev Container "máquina do Claude": **Claude Code + PostgreSQL embutido + MCPs + toolkit de dev**,
em **Docker puro**. Pensado pra ser reutilizado em N projetos (1 imagem publicada → N projetos),
com o **Remote Control (`/remote-control`) funcionando** — o que não acontece no sandbox `sbx`.

## Por que existe

Esse setup nasceu como alternativa ao template `sbx` (Docker Sandboxes). No sbx, o
`/remote-control` cai em segundos: o proxy MITM do sbx reescreve o header `Authorization`
de toda chamada a `api.anthropic.com` e atropela o token de sessão do *worker* do Remote
Control (worker → `401`, SSE → `403`, `4091 recovery exhausted`). Num Dev Container (Docker
puro, **sem MITM**), o token chega intacto e o **RC conecta e fica de pé** — comprovado
(`SSETransport: Connected` / `state=connected` / `Remote Control active`).
Detalhes em [`.devcontainer/SBX-VS-DEVCONTAINER.md`](.devcontainer/SBX-VS-DEVCONTAINER.md).

## O que vem dentro

- **PostgreSQL** embutido (auto-start, trust auth em loopback), dados persistidos em volume nomeado.
- **MCPs**: `postgres` (local) e `notion` (HTTP) pré-registrados; `github` se houver token.
- **Claude Code** instalado no `postCreate`; onboarding/workspace-trust pré-aceitos (RC inicia direto).
- **Dev tools**: ripgrep, fd, jq, tmux, vim, tree, bat, build-essential, python3, github-mcp-server.
- **Auth**: monta o `~/.claude/.credentials.json` do host → token standalone real (RC funciona).

## Imagem publicada

```
ghcr.io/thiagocarmona/claude-pg-devcontainer:latest
```

Publicada automaticamente pelo GitHub Actions ([`.github/workflows/publish.yml`](.github/workflows/publish.yml))
a cada push que altere o Dockerfile/scripts — sem PAT manual (usa o `GITHUB_TOKEN` do repo).

## Uso rápido

### Em outro projeto (consumir a imagem — modelo recomendado)
Crie `.devcontainer/devcontainer.json` no repo alvo com o conteúdo de
[`.devcontainer/devcontainer.consumer.example.json`](.devcontainer/devcontainer.consumer.example.json)
e abra: **VS Code → Reopen in Container**, ou `devcontainer up --workspace-folder .`.
Cada projeto sobe isolado (volumes próprios por projeto). Guia completo em
[`.devcontainer/REUSE.md`](.devcontainer/REUSE.md).

### Neste repo (desenvolver o próprio template)
"Reopen in Container" aqui builda o `Dockerfile` local (dogfooding). Para publicar uma nova
versão da imagem à mão: `bash .devcontainer/publish-image.sh` (ou só deixe o CI publicar).

### Fora do VS Code
```bash
devcontainer up   --workspace-folder .      # cria/inicia + lifecycle (sobe o Postgres)
devcontainer exec --workspace-folder . claude   # roda o agente -> /remote-control
# ou docker puro: docker start <cid> && docker exec -it -u vscode <cid> bash
```

## Pré-requisitos
- Docker Desktop (Windows/WSL2, macOS ou Linux).
- `~/.claude/.credentials.json` no host (login do Claude Code) — é o token montado no container.
- Package do GHCR público (este é) ou `docker login ghcr.io` com `read:packages`.

## Notas de segurança (conscientes)
- **Workspace-trust auto-aceito** no `postCreate` (necessário pro RC headless; é seu container, seu repo).
- **Bind do `.credentials.json` do host** é read-write: comprometer o container = expor a credencial do host.
- **Supply chain**: `github-mcp-server` vem de `latest` (smoke-test `--version`, sem checksum) e o
  instalador do Claude é `curl|bash`. Base pinada por digest; features pinadas via `devcontainer-lock.json`.

## Trade-off vs sbx
O Dev Container abre mão do **isolamento de egress** do sbx (sem proxy MITM / network policy).
Em troca: Remote Control funcionando, conexão nativa do VS Code, e filesystem sem o bug de
`unlink` do virtiofs. Isolamento de rede forte → sbx; RC / DX de VS Code → Dev Container.
