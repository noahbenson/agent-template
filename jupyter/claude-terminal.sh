#!/usr/bin/env bash
# --
# Edits have been made by the LLM since the last human review:
#   - persistent screen session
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

# ttyd runs its command once per client connection. Keep Claude in a named
# screen session so closing the browser tab detaches it instead of ending it;
# the next connection reattaches. Start a new session detached and then attach
# it, which avoids screen's startup message. Ctrl-] is the screen prefix,
# leaving Ctrl-A for Claude's line editing. Keep the session socket in writable
# scratch space because /run is not guaranteed to be writable under Apptainer.
SCREENDIR="${TMPDIR:-/tmp}/claude-screen"
mkdir -p -m 700 "${SCREENDIR}"
export SCREENDIR
screen -wipe >/dev/null 2>&1 || true
exec ttyd \
    --port "${port}" \
    --interface 127.0.0.1 \
    --writable \
    --client-option disableReconnect=true \
    --client-option macOptionIsMeta=true \
    --base-path "${base}${name}/" \
    bash -c '
        session="$(screen -ls 2>/dev/null | sed -n "s/^[[:space:]]*\([0-9][0-9]*\.$1\)[[:space:]].*/\1/p" | head -n 1)"
        if [ -n "${session}" ]; then
            exec screen -e "^]^]" -d -r "${session}"
        fi
        screen -e "^]^]" -dmS "$1" "$2"
        exec screen -e "^]^]" -r "$1"
    ' _ "${name}" /usr/local/bin/claude
