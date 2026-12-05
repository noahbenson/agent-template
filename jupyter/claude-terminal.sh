#!/usr/bin/env bash
# Launcher helper for jupyter-server-proxy: serve a writable ttyd terminal on
# the port chosen by the proxy, under the Jupyter base URL, and run `claude`.
set -euo pipefail

port="${1:?missing port}"
base="${2:-/}"

case "${base}" in
    */) ;;
    *) base="${base}/" ;;
esac

exec ttyd \
    --port "${port}" \
    --writable \
    --base-path "${base}claude/" \
    /usr/local/bin/claude
