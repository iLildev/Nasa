#!/bin/sh
# Hostless.cloud direct-worker entrypoint.
# Deliberately bypasses s6-overlay, stage2-hook.sh, and main-wrapper.sh.
set -eu

export HERMES_HOME="${HERMES_HOME:-/tmp/hermes-data}"
export HERMES_WRITE_SAFE_ROOT="$HERMES_HOME"
export HOME="$HERMES_HOME"
export TMPDIR="${TMPDIR:-/tmp}"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp/hermes-runtime}"
export MALLOC_ARENA_MAX="${MALLOC_ARENA_MAX:-2}"
export PATH="/opt/hermes/.venv/bin:/opt/hermes/bin:/usr/local/bin:/usr/bin:/bin:${PATH:-}"

if [ -L "$HERMES_HOME" ]; then
    echo "[hostless] ERROR: refusing symlinked HERMES_HOME=$HERMES_HOME" >&2
    exit 1
fi

mkdir -p "$HERMES_HOME" "$HERMES_HOME/cache" "$HERMES_HOME/cron" \
    "$HERMES_HOME/logs" "$HERMES_HOME/logs/gateways" \
    "$HERMES_HOME/memories" "$HERMES_HOME/profiles" \
    "$HERMES_HOME/sessions" "$HERMES_HOME/skills" \
    "$HERMES_HOME/workspace" "$HERMES_HOME/home" \
    "$XDG_RUNTIME_DIR"
chmod 0700 "$HERMES_HOME" "$XDG_RUNTIME_DIR"

if [ ! -w "$HERMES_HOME" ]; then
    echo "[hostless] ERROR: HERMES_HOME is not writable: $HERMES_HOME" >&2
    exit 1
fi

if [ ! -f "$HERMES_HOME/config.yaml" ] && [ -f /opt/hermes/cli-config.yaml.example ]; then
    cp /opt/hermes/cli-config.yaml.example "$HERMES_HOME/config.yaml"
    chmod 0600 "$HERMES_HOME/config.yaml"
fi

if [ ! -f "$HERMES_HOME/SOUL.md" ] && [ -f /opt/hermes/docker/SOUL.md ]; then
    cp /opt/hermes/docker/SOUL.md "$HERMES_HOME/SOUL.md"
fi

if [ ! -f "$HERMES_HOME/.env" ]; then
    (umask 077 && : > "$HERMES_HOME/.env")
fi

# API_SERVER_KEY is required by the gateway's loopback API server. Generate a
# once-per-ephemeral-home key only when neither the environment nor .env has one.
if [ -z "${API_SERVER_KEY:-}" ] && ! grep -q '^API_SERVER_KEY=..*' "$HERMES_HOME/.env" 2>/dev/null; then
    key="$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n')"
    if [ -n "$key" ]; then
        printf 'API_SERVER_KEY=%s\n' "$key" >> "$HERMES_HOME/.env"
        export API_SERVER_KEY="$key"
    fi
    unset key
fi
chmod 0600 "$HERMES_HOME/.env"

if [ "$#" -eq 0 ]; then
    set -- gateway run
fi

exec /opt/hermes/.venv/bin/hermes "$@"
