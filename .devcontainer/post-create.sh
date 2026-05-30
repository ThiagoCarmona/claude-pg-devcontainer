#!/usr/bin/env bash
# postCreate: instala o Claude Code, registra MCPs e pré-aceita onboarding/trust
# do workspace (senão o Claude abre no prompt de "trust this folder" e o
# /remote-control não inicia). Idempotente — seguro re-rodar.
set -uo pipefail

export PATH="${HOME}/.local/bin:${PATH}"

# --- Claude Code -----------------------------------------------------------
if ! command -v claude >/dev/null 2>&1; then
    echo "==> Instalando Claude Code..."
    curl -fsSL https://claude.ai/install.sh | bash \
      || curl -fsSL https://claude.com/install.sh | bash \
      || npm install -g @anthropic-ai/claude-code \
      || echo "WARN: falha ao instalar Claude Code pelos métodos conhecidos"
fi
hash -r 2>/dev/null || true

if command -v claude >/dev/null 2>&1; then
    echo "==> Claude Code: $(claude --version 2>&1 | head -1)"
else
    echo "ERRO: 'claude' não encontrado no PATH após instalação — abortando postCreate" >&2
    exit 1
fi

# --- MCPs locais (postgres / github se houver token / notion http) ---------
echo "==> Registrando MCPs..."
/usr/local/bin/bootstrap-mcps || echo "WARN: bootstrap-mcps retornou não-zero"

# --- Warm-up da conta + pré-aceite de onboarding/trust ---------------------
# Popula oauthAccount (organizationUuid é exigido pela elegibilidade do RC) e
# marca o workspace como confiável, pra o Claude abrir direto no REPL.
echo "==> Aquecendo conta + aceitando workspace trust..."
claude auth status >/dev/null 2>&1 || true

WS="${PWD}"
python3 - "$WS" <<'PY' || echo "WARN: falha ao semear onboarding/trust"
import json, os, sys
p = os.path.expanduser("~/.claude.json")
wp = sys.argv[1]
j = json.load(open(p)) if os.path.exists(p) else {}
j["hasCompletedOnboarding"] = True
j["lastOnboardingVersion"] = "2.1.27"
j.setdefault("projects", {})
proj = j["projects"].get(wp, {})
proj.update({
    "hasTrustDialogAccepted": True,
    "projectOnboardingSeenCount": 1,
    "hasClaudeMdExternalIncludesApproved": True,
    "hasClaudeMdExternalIncludesWarningShown": True,
})
j["projects"][wp] = proj
json.dump(j, open(p, "w"), indent=2)
print("   onboarding/trust OK para", wp)
PY

echo "==> postCreate concluído. /remote-control deve funcionar (sem MITM, token standalone)."
