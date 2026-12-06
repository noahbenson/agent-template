#!/usr/bin/env bash
# Launcher helper for jupyter-server-proxy: serve a writable ttyd terminal on
# the port chosen by the proxy, under the Jupyter base URL, and run `claude`.
set -euo pipefail

port="${1:?missing port}"
base="${2:-/}"
name="${3:-claude}"

case "${base}" in
    */) ;;
    *) base="${base}/" ;;
esac

case "${name}" in
    ""|*[!a-z0-9-]*)
        echo "invalid server name: ${name}" >&2
        exit 2
        ;;
esac

exec ttyd \
    --port "${port}" \
    --interface 127.0.0.1 \
    --writable \
    --once \
    --client-option disableReconnect=true \
    --client-option macOptionIsMeta=true \
    --client-option theme=dark \
    --base-path "${base}${name}/" \
    /usr/local/bin/claude
