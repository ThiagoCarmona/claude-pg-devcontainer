#!/usr/bin/env bash
# devcontainer-only: (re)cria o cluster apt-postgres SE o volume nomeado montado
# em /var/lib/postgresql vier vazio (primeiro run / rebuild). Idempotente.
# NÃO é usado no template sbx — lá o data dir vive no disco persistente da microVM,
# e o start-postgres.sh (compartilhado) permanece intacto.
set -euo pipefail

PG_VERSION="$(ls /etc/postgresql/ 2>/dev/null | head -n1 || true)"
if [[ -z "${PG_VERSION}" ]]; then
    echo "devcontainer-pg-init: nenhuma versão em /etc/postgresql/" >&2
    exit 1
fi

DATA_DIR="/var/lib/postgresql/${PG_VERSION}/main"

# um volume nomeado novo entra como root:root e pode resetar o dono do parent
chown postgres:postgres /var/lib/postgresql
mkdir -p "/var/lib/postgresql/${PG_VERSION}"
chown -R postgres:postgres "/var/lib/postgresql/${PG_VERSION}"

# cluster ausente OU data dir vazio (volume novo) -> (re)criar
if [[ ! -s "${DATA_DIR}/PG_VERSION" ]]; then
    echo "==> data dir vazio; recriando cluster ${PG_VERSION}/main..."
    pg_dropcluster "${PG_VERSION}" main >/dev/null 2>&1 || true
    pg_createcluster "${PG_VERSION}" main --datadir "${DATA_DIR}" >/dev/null
    # reaplica trust auth loopback (pg_createcluster regenera os confs)
    CONF_DIR="/etc/postgresql/${PG_VERSION}/main"
    {
        echo "local   all             all                                     trust"
        echo "host    all             all             127.0.0.1/32            trust"
        echo "host    all             all             ::1/128                 trust"
    } > "${CONF_DIR}/pg_hba.conf"
    sed -i "s/^#\?listen_addresses.*/listen_addresses = 'localhost'/" "${CONF_DIR}/postgresql.conf"
    chown -R postgres:postgres "${CONF_DIR}"
    echo "==> cluster ${PG_VERSION}/main criado em ${DATA_DIR}"
else
    echo "==> cluster ${PG_VERSION}/main já populado; mantendo dados."
fi
