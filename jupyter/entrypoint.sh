#!/usr/bin/env bash
# Container entrypoint. It runs as jovyan (the image's default user), seeds the
# persistent Claude config, syncs the template instructions/skills, and starts
# JupyterLab with /work as the root directory.
set -euo pipefail

if [ "${AGENT_STARTED_BY_WRAPPER:-}" != "1" ]; then
    echo "ERROR: Start this project with bin/agent-start." >&2
    echo "Plain docker compose cannot choose TCP vs Unix-socket mode from AGENT_PORT." >&2
    exit 1
fi

# Git identity for commits made by the agent inside the container. Committer
# values are blank by default in .env and fall back to the author values.
export GIT_AUTHOR_NAME="${GIT_AUTHOR_NAME:-Agent}"
export GIT_AUTHOR_EMAIL="${GIT_AUTHOR_EMAIL:-agent@localhost}"
export GIT_COMMITTER_NAME="${GIT_COMMITTER_NAME:-$GIT_AUTHOR_NAME}"
export GIT_COMMITTER_EMAIL="${GIT_COMMITTER_EMAIL:-$GIT_AUTHOR_EMAIL}"

CFG="${CLAUDE_CONFIG_DIR:-/sessions/claude}"
mkdir -p "${CFG}/projects" "${CFG}/skills"

# Seed user-scope config only on first use, so an existing handoff is preserved.
if [ ! -f "${CFG}/settings.json" ]; then
    cp /usr/local/share/agent/settings.json "${CFG}/settings.json"
fi
if [ ! -f "${CFG}/.claude.json" ]; then
    cp /usr/local/share/agent/claude-config.json "${CFG}/.claude.json"
fi

# The outer repository's CLAUDE.md and skills are the source of truth. They are
# mounted read-only at /agent; copy them into the config directory each start.
if [ -f /agent/CLAUDE.md ]; then
    cp -f /agent/CLAUDE.md "${CFG}/CLAUDE.md"
fi
if [ -d /agent/skills ]; then
    rm -rf "${CFG}/skills"
    mkdir -p "${CFG}/skills"
    cp -a /agent/skills/. "${CFG}/skills/"
fi

# Set the JupyterLab application/browser-tab title.
mkdir -p "${HOME}/.jupyter/labconfig"
python - <<'PY'
import json
import os
from pathlib import Path

title = os.environ.get("AGENT_TITLE") or "JupyterLab"
path = Path.home() / ".jupyter" / "labconfig" / "page_config.json"
path.parent.mkdir(parents=True, exist_ok=True)
config = {
    "appName": title,
    "disabledExtensions": {
        "@jupyterlab/apputils-extension:announcements": True,
    },
}
path.write_text(json.dumps(config, indent=2) + "\n", encoding="utf-8")
PY

# As a non-root user, docker-stacks' start.sh skips its privilege-drop branch,
# runs the before-notebook hooks (including conda activation), and executes the
# command as the current user. Do not call start-notebook.sh directly: it
# bypasses start.sh's hooks.
args=(--ServerApp.root_dir=/work)
if [ "${AGENT_PORT:-}" = "sock" ]; then
    # JupyterLab listens only on the host-mounted Unix socket. Remove a stale
    # socket (only one container may use this directory) and disable token and
    # password authentication; the 0600 socket is the security boundary.
    if [ ! -d /sock ] || [ ! -w /sock ]; then
        echo "ERROR: /sock is missing or not writable." >&2
        exit 1
    fi
    rm -f /sock/0
    # Jupyter reads these from the environment; unset them so only the Unix
    # socket is used and authentication is disabled.
    unset JUPYTER_TOKEN JUPYTER_TOKEN_FILE JUPYTER_PORT
    args+=(
        --ServerApp.sock=/sock/0
        --ServerApp.sock_mode=0600
        --IdentityProvider.token=
        --PasswordIdentityProvider.hashed_password=
    )
else
    args+=(--ServerApp.port="${JUPYTER_PORT:-8888}")
    if [ -n "${JUPYTER_TOKEN:-}" ]; then
        args+=(--IdentityProvider.token="${JUPYTER_TOKEN}")
    fi
fi
exec /usr/local/bin/start.sh /usr/local/bin/start-notebook.py "${args[@]}" "$@"
