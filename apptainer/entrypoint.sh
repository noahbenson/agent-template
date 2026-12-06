#!/usr/bin/env bash
# Apptainer entrypoint: expose the host keyproxy Unix socket to Claude as a
# loopback HTTP endpoint, then hand off to the shared Jupyter entrypoint.
set -euo pipefail

if [ -n "${KEYPROXY_SOCKET:-}" ]; then
    command -v socat >/dev/null 2>&1 || {
        echo "ERROR: socat is required for the keyproxy relay." >&2
        exit 1
    }
    for _ in $(seq 1 20); do
        if [ -S "${KEYPROXY_SOCKET}" ]; then
            break
        fi
        sleep 1
    done
    if [ ! -S "${KEYPROXY_SOCKET}" ]; then
        echo "ERROR: keyproxy socket not found: ${KEYPROXY_SOCKET}" >&2
        exit 1
    fi
    socat "TCP-LISTEN:${KEYPROXY_PORT:-4141},bind=127.0.0.1,reuseaddr,fork" \
        "UNIX-CONNECT:${KEYPROXY_SOCKET}" \
        >/tmp/keyproxy-relay.log 2>&1 &
fi

exec /usr/local/bin/agent-entrypoint.sh "$@"
