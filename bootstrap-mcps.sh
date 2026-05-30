#!/usr/bin/env bash
# First-boot bootstrap: register local MCPs in user scope.
# Idempotent via marker file; safe to re-run.
#
# Uses direct JSON inspection (not `claude mcp list`) because list performs
# HTTP health-checks against remote MCPs that stall for 30+ seconds.

set -euo pipefail

MARKER="${HOME}/.mcp-bootstrapped"
CONFIG="${HOME}/.claude.json"

[[ -f "${MARKER}" ]] && exit 0

if ! command -v claude >/dev/null 2>&1; then
    echo "bootstrap-mcps: 'claude' not found, skipping" >&2
    exit 0
fi

# Read installed MCP names fast, via jq on the config JSON (no network calls)
installed_has() {
    local name="$1"
    [[ -f "${CONFIG}" ]] || return 1
    jq -er --arg n "$name" '.mcpServers[$n] // empty' "${CONFIG}" >/dev/null 2>&1
}

register_if_absent() {
    local name="$1"
    shift
    if ! installed_has "${name}"; then
        claude mcp add --scope user "${name}" "$@" >/dev/null 2>&1 || \
            echo "bootstrap-mcps: failed to add ${name}" >&2
    fi
}

# NOTE: filesystem MCP removed intentionally. Claude Code has native Read/Write/Edit/
# Glob/Grep tools that cover all filesystem needs, and the @modelcontextprotocol/
# server-filesystem writes files via an atomic tmp+rename dance that leaks
# orphan *.tmp.N.* files on virtiofs-over-NTFS (Windows host workspace).

# Postgres MCP pointed at the local cluster
register_if_absent postgres -- npx -y @modelcontextprotocol/server-postgres \
    "postgresql://postgres@localhost:5432/postgres"

# GitHub MCP (official binary) — exposes all toolsets including Projects, Actions,
# Discussions, Secrets, Code Security, etc. Requires a GitHub token.
#
# Opt-in later with:
#   export GITHUB_PERSONAL_ACCESS_TOKEN=$(gh auth token)
#   rm ~/.mcp-bootstrapped && bootstrap-mcps
#
# For GitHub Projects (v2) you additionally need the `project` scope:
#   gh auth refresh -h github.com -s project,read:project
if [[ -n "${GITHUB_PERSONAL_ACCESS_TOKEN:-}" ]] && [[ -x /usr/local/bin/github-mcp-server ]]; then
    register_if_absent github \
        -e "GITHUB_PERSONAL_ACCESS_TOKEN=${GITHUB_PERSONAL_ACCESS_TOKEN}" \
        -e "GITHUB_TOOLSETS=all" \
        -- /usr/local/bin/github-mcp-server stdio
fi

# Notion MCP (HTTP remoto, server oficial). Primeira chamada de tool dispara OAuth:
# Claude Code imprime URL, usuário abre no browser do host, autoriza, token fica em
# ~/.claude/.credentials.json e persiste entre sbx stop/run.
# NÃO confundir com o "claude.ai Notion" (proxy subscription-managed) — aquele é
# injetado pelo proxy, usa fluxo OAuth proxy-managed que não persiste no sandbox.
register_if_absent notion --transport http https://mcp.notion.com/mcp

touch "${MARKER}"
