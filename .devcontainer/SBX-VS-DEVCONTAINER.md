# sbx vs. Dev Container — Remote Control e a alternativa em Docker puro

Documento de referência sobre **por que o `/remote-control` (CCR v2) não funciona dentro
do sandbox `sbx`** e sobre o **`.devcontainer/` deste repo** como alternativa em Docker
puro onde o RC funciona.

Os dois blocos abaixo são feitos pra colar direto no `README.md` e/ou `CLAUDE.md`:
o bloco 1 estende a tabela de Troubleshooting existente; o bloco 2 é uma seção nova.

---

## Bloco 1 — Troubleshooting (colar no README.md / CLAUDE.md)

Linha de tabela compatível com a tabela `| Sintoma | Causa provável | Ação |` existente:

```markdown
| `/remote-control` cria a sessão (aparece no claude.ai) mas cai em segundos com `code 4091 "recovery exhausted"` | O MITM do sbx (`gateway.docker.internal:3128`) reescreve o header `Authorization` de **toda** requisição a `api.anthropic.com`, atropelando o token de sessão do worker do RC. As chamadas `GET/PUT .../v1/code/sessions/{id}/worker` voltam `401` e o SSE `.../worker/events/stream` volta `403 (permanent)`. | Limitação estrutural do sbx — **não tem fix dentro do sandbox**. Use o Dev Container (Docker puro, sem MITM) — ver "Alternativa: Dev Container". Para confirmar o sintoma: rodar `claude` com `/remote-control` e ler `~/.claude/debug/<uuid>.txt` → `GET .../worker returned 401`, `SSETransport: HTTP 403 (permanent)`, `4091 recovery exhausted`. |
```

### Por que o `/remote-control` não funciona no sbx

O sbx força **todo o egress** por um proxy MITM (`gateway.docker.internal:3128`, CA
"Docker Sandboxes Proxy CA") e a autenticação é proxy-managed: o token em
`~/.claude/.credentials.json` é "Invalid bearer token" (HTTP 401) quando usado direto —
só funciona porque o proxy injeta/substitui o `Authorization` em trânsito (um
`claude auth logout && login` dentro do sandbox regenera o token byte-a-byte idêntico e
continua 401 direto; há um broker de credenciais no host do sbx). O Remote Control até
**cria** a sessão (o `POST .../v1/code/sessions` funciona e ela aparece no app), e o token
do worker chega intacto porque vem de `bridge.claudeusercontent.com` (pass-through, sem
MITM). Mas as chamadas seguintes ao **worker** vão pra `api.anthropic.com`, onde o MITM
sobrescreve o `Authorization` com o token proxy-managed e descarta o token de sessão do
worker — daí `401` no `/worker`, `403 permanent` no SSE de eventos, e a sessão morre com
`4091 "recovery exhausted"`. (O bloqueio de `statsig.anthropic.com` pela policy `balanced`
é real, mas **não** é o que derruba o RC.)

---

## Bloco 2 — Seção nova (colar no README.md)

```markdown
## Alternativa: Dev Container (quando precisar de Remote Control)

Este repo inclui um `.devcontainer/` que roda em **Docker puro** (sem o MITM do sbx).
Sem proxy reescrevendo o `Authorization`, o **Remote Control (`/remote-control`) funciona**:
o `.devcontainer/devcontainer.json` monta o `~/.claude/.credentials.json` do host (token
standalone real) dentro do container, então o token do worker chega intacto a
`api.anthropic.com`. Comprovado em Dev Container: o debug mostra `SSETransport: Connected`,
`handleStateChange state=connected`, `Remote Control active` e recebe `control_request` —
exatamente o que falha no sbx.

### Quando usar cada um

| Use **sbx** quando | Use **Dev Container** quando |
|---|---|
| Quer **isolamento de rede forte** — todo egress passa pelo proxy MITM, sujeito à network policy (`balanced` etc.) | Precisa de **Remote Control** (pilotar o agente pelo app claude.ai / celular) |
| Roda **vários sandboxes em paralelo**, cada um descartável (`sbx rm && sbx run`) | Quer a **conexão nativa do VS Code** ("Reopen in Container", terminal e extensões integrados) |
| Não depende de RC nem de operações de delete no workspace | Quer evitar o **bug de delete/unlink do virtiofs** (`rm`, `git clean`, `rm -rf node_modules` falham com `Invalid argument` no sbx; no Docker puro funcionam normalmente) |

### Trade-off

O Dev Container **abre mão do isolamento de egress** do sbx: não há proxy MITM nem network
policy, então o container fala com a rede como qualquer processo Docker no host. Em troca,
você ganha o Remote Control funcionando, a conexão nativa do VS Code e o filesystem sem o
bug de unlink do virtiofs. Escolha conforme a prioridade: **isolamento de rede → sbx**;
**Remote Control / DX de VS Code → Dev Container**.

### Como subir

Via CLI (precisa do `@devcontainers/cli`):

```bash
devcontainer up --workspace-folder .
```

Ou pelo VS Code: abrir a pasta do repo e usar **"Reopen in Container"**
(F1 → *Dev Containers: Reopen in Container*). O `postCreateCommand` instala o Claude Code,
registra os MCPs e pré-aceita o onboarding/trust do workspace, de forma que o `/remote-control`
inicie direto.
```
