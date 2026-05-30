#!/usr/bin/env bash
# Start the PostgreSQL cluster (if not running) and wait until ready.
# Intended to be called via sudo; safe to re-run (idempotent).

set -euo pipefail

PG_VERSION="$(ls /etc/postgresql/ 2>/dev/null | head -n1 || true)"
if [[ -z "${PG_VERSION}" ]]; then
    echo "start-postgres: no PostgreSQL cluster found under /etc/postgresql/" >&2
    exit 1
fi

CLUSTER="main"
TIMEOUT_SECONDS="${PG_READY_TIMEOUT:-30}"

if ! pg_isready -q 2>/dev/null; then
    pg_ctlcluster "${PG_VERSION}" "${CLUSTER}" start >/dev/null
fi

for ((i = 1; i <= TIMEOUT_SECONDS; i++)); do
    if pg_isready -q 2>/dev/null; then
        echo "PostgreSQL ${PG_VERSION} (cluster=${CLUSTER}) ready on localhost:5432"
        exit 0
    fi
    sleep 1
done

echo "start-postgres: PostgreSQL did not become ready within ${TIMEOUT_SECONDS}s" >&2
pg_ctlcluster "${PG_VERSION}" "${CLUSTER}" status >&2 || true
exit 1
