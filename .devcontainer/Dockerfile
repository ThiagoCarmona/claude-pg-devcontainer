# Dev Container image: Claude Code + PostgreSQL (embedded) + dev toolkit + MCPs.
#
# Diferente do Dockerfile do sbx: SEM multi-stage/colapso de layers (Docker puro
# não tem o limite de ~24 virtio-disks do gvisor), SEM sshd (o editor conecta
# nativamente no container), SEM Gemini. Postgres roda embutido no mesmo container
# (escolha do dono), com trust auth em loopback.
# Base pinada por digest (reprodutibilidade / supply-chain). Reavaliar ao atualizar.
FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04@sha256:d94c97dd9cacf183d0a6fd12a8e87b526e9e928307674ae9c94139139c0c6eae

USER root

RUN set -eux; \
    apt-get update; \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        postgresql \
        postgresql-contrib \
        python3 \
        python3-pip \
        python3-venv \
        ripgrep \
        fd-find \
        jq \
        tmux \
        vim \
        tree \
        bat \
        less \
        unzip \
        zip \
        build-essential \
        curl \
        wget \
        gnupg \
        ca-certificates; \
    rm -rf /var/lib/apt/lists/*; \
    ln -sf /usr/bin/fdfind /usr/local/bin/fd; \
    ln -sf /usr/bin/batcat /usr/local/bin/bat; \
    # --- postgres trust auth (container-local only) ------------------------
    PG_VERSION="$(ls /etc/postgresql/ | head -n1)"; \
    CONF_DIR="/etc/postgresql/${PG_VERSION}/main"; \
    { \
        echo "local   all             all                                     trust"; \
        echo "host    all             all             127.0.0.1/32            trust"; \
        echo "host    all             all             ::1/128                 trust"; \
    } > "${CONF_DIR}/pg_hba.conf"; \
    sed -i "s/^#\?listen_addresses.*/listen_addresses = 'localhost'/" "${CONF_DIR}/postgresql.conf"; \
    chown -R postgres:postgres /var/lib/postgresql /etc/postgresql /var/log/postgresql /var/run/postgresql; \
    # --- GitHub MCP server (binário oficial) -------------------------------
    curl -sSL \
        https://github.com/github/github-mcp-server/releases/latest/download/github-mcp-server_Linux_x86_64.tar.gz \
        -o /tmp/gh-mcp.tar.gz; \
    tar -xzf /tmp/gh-mcp.tar.gz -C /tmp github-mcp-server; \
    install -m 0755 /tmp/github-mcp-server /usr/local/bin/github-mcp-server; \
    rm -f /tmp/gh-mcp.tar.gz /tmp/github-mcp-server; \
    /usr/local/bin/github-mcp-server --version; \
    # --- sudo passwordless pro vscode controlar o postgres -----------------
    echo 'vscode ALL=(ALL) NOPASSWD: /usr/bin/pg_ctlcluster, /usr/bin/pg_isready, /usr/local/bin/start-postgres, /usr/local/bin/devcontainer-pg-init' \
        > /etc/sudoers.d/postgres-nopasswd; \
    chmod 0440 /etc/sudoers.d/postgres-nopasswd; \
    # --- diretório de credenciais do vscode (mount do host entra aqui) -----
    mkdir -p /home/vscode/.claude; \
    chown -R vscode:vscode /home/vscode/.claude

# helper scripts reaproveitados do template sbx (context = raiz do repo)
# Scripts embutidos na imagem (start-postgres/bootstrap-mcps da raiz; os demais de .devcontainer/).
# Assim a imagem publicada é autocontida: consumidores usam só "image" sem arquivos locais.
COPY start-postgres.sh                      /usr/local/bin/start-postgres
COPY bootstrap-mcps.sh                      /usr/local/bin/bootstrap-mcps
COPY .devcontainer/post-create.sh           /usr/local/bin/post-create
COPY .devcontainer/devcontainer-pg-init.sh  /usr/local/bin/devcontainer-pg-init
RUN sed -i 's/\r$//' /usr/local/bin/start-postgres /usr/local/bin/bootstrap-mcps /usr/local/bin/post-create /usr/local/bin/devcontainer-pg-init; \
    chmod 0755 /usr/local/bin/start-postgres /usr/local/bin/bootstrap-mcps /usr/local/bin/post-create /usr/local/bin/devcontainer-pg-init

ENV PGHOST=localhost \
    PGPORT=5432 \
    PGUSER=postgres \
    PGDATABASE=postgres
