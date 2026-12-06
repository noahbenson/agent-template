#!/usr/bin/env bash
# --
# Edits have been made by the LLM since the last human review:
#   - model pricing defaults in Claude settings
# Container entrypoint. It runs as jovyan (the image's default user), seeds the
# persistent Claude config, syncs the template instructions/skills, and starts
# JupyterLab with /work as the root directory.
set -euo pipefail

case "${AGENT_UI:-lab}" in
    lab|notebook) ;;
    *)
        echo "ERROR: AGENT_UI must be 'lab' or 'notebook'." >&2
        exit 1
        ;;
esac
export AGENT_UI="${AGENT_UI:-lab}"

if [ "${AGENT_STARTED_BY_WRAPPER:-}" != "1" ]; then
    echo "ERROR: Start this project with bin/agent-start." >&2
    exit 1
fi

# Git identity for commits made by the agent inside the container. Committer
# values are blank by default in .env and fall back to the author values.
export GIT_AUTHOR_NAME="${GIT_AUTHOR_NAME:-Agent}"
export GIT_AUTHOR_EMAIL="${GIT_AUTHOR_EMAIL:-agent@localhost}"
export GIT_COMMITTER_NAME="${GIT_COMMITTER_NAME:-$GIT_AUTHOR_NAME}"
export GIT_COMMITTER_EMAIL="${GIT_COMMITTER_EMAIL:-$GIT_AUTHOR_EMAIL}"

CFG="${CLAUDE_CONFIG_DIR:-/sessions/claude}"
mkdir -p "${CFG}/projects" "${CFG}/skills" "${CFG}/themes"
if [ -f /usr/local/share/agent/themes/high-contrast-black.json ] \
    && [ ! -f "${CFG}/themes/high-contrast-black.json" ]; then
    cp /usr/local/share/agent/themes/high-contrast-black.json \
        "${CFG}/themes/high-contrast-black.json"
fi

# Stage image-provided home templates into the writable home. Docker bakes
# these into /home/jovyan; Apptainer binds a host-owned home instead.
if [ -f /usr/local/share/agent/emacs.el ] && [ ! -f "${HOME}/.emacs" ]; then
    cp /usr/local/share/agent/emacs.el "${HOME}/.emacs"
    chmod 644 "${HOME}/.emacs"
fi
mkdir -p "${HOME}/.emacs.d/bak"
chmod 755 "${HOME}/.emacs.d" "${HOME}/.emacs.d/bak" 2>/dev/null || true
terminal_settings="${HOME}/.jupyter/lab/user-settings/@jupyterlab/terminal-extension/plugin.jupyterlab-settings"
if [ -f /usr/local/share/agent/terminal.jupyterlab-settings.json ] && [ ! -f "${terminal_settings}" ]; then
    mkdir -p "$(dirname "${terminal_settings}")"
    cp /usr/local/share/agent/terminal.jupyterlab-settings.json "${terminal_settings}"
fi

# Seed user-scope config only on first use, so an existing handoff is preserved.
if [ ! -f "${CFG}/settings.json" ]; then
    cp /usr/local/share/agent/settings.json "${CFG}/settings.json"
fi
if [ ! -f "${CFG}/.claude.json" ]; then
    cp /usr/local/share/agent/claude-config.json "${CFG}/.claude.json"
fi

# Add template defaults to an existing settings file without replacing values
# the user configured.
python3 - "${CFG}/settings.json" /usr/local/share/agent/settings.json <<'PY'
import json
import sys
from pathlib import Path

path = Path(sys.argv[1])
defaults_path = Path(sys.argv[2])
try:
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError("settings root is not an object")
    defaults = json.loads(defaults_path.read_text(encoding="utf-8"))
    if not isinstance(defaults, dict):
        defaults = {}
    changed = False
    if data.get("theme") in (None, "dark", "auto"):
        data["theme"] = "custom:high-contrast-black"
        changed = True
    if "statusLine" not in data:
        data["statusLine"] = {
            "type": "command",
            "command": "/usr/local/bin/agent-statusline",
            "padding": 0,
        }
        changed = True
    default_pricing = defaults.get("modelPricing")
    if isinstance(default_pricing, dict):
        pricing = data.setdefault("modelPricing", {})
        if isinstance(pricing, dict):
            default_overrides = default_pricing.get("overrides")
            if isinstance(default_overrides, dict):
                overrides = pricing.setdefault("overrides", {})
                if isinstance(overrides, dict):
                    for model_id, rates in default_overrides.items():
                        if model_id not in overrides:
                            overrides[model_id] = rates
                            changed = True
    for key, value in {
        "tui": "fullscreen",
        "autoScrollEnabled": True,
        "wheelScrollAccelerationEnabled": True,
    }.items():
        if key not in data:
            data[key] = value
            changed = True
    if changed:
        path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
except (OSError, UnicodeDecodeError, json.JSONDecodeError, ValueError) as exc:
    print(
        f"Warning: could not update the template settings in {path}: {exc}",
        file=sys.stderr,
    )
PY

# JupyterLab user settings: line numbers by default and, when requested, the
# high-contrast theme. These are per-plugin settings, separate from Claude Code
# settings.
python3 - "${HOME}/.jupyter/lab/user-settings" "${AGENT_JUPYTER_HIGHCONTRAST:-0}" <<'PY'
import json
import sys
from pathlib import Path

settings_root = Path(sys.argv[1])
high_contrast = sys.argv[2].strip().lower() in {"1", "true", "yes", "on"}


def load(path: Path) -> dict:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError):
        return {}
    return data if isinstance(data, dict) else {}


def write(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")


tracker = (
    settings_root
    / "@jupyterlab"
    / "notebook-extension"
    / "tracker.jupyterlab-settings"
)
data = load(tracker)
changed = False
for key in ("codeCellConfig", "markdownCellConfig"):
    config = data.setdefault(key, {})
    if isinstance(config, dict) and "lineNumbers" not in config:
        config["lineNumbers"] = True
        changed = True
if changed:
    write(tracker, data)

if high_contrast:
    themes = (
        settings_root
        / "@jupyterlab"
        / "apputils-extension"
        / "themes.jupyterlab-settings"
    )
    theme_data = load(themes)
    theme_data["theme"] = "JupyterLab Dark High Contrast"
    write(themes, theme_data)
PY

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
if [ "${AGENT_RUNTIME:-}" = "apptainer" ] && [ "${AGENT_PORT:-}" != "sock" ]; then
    args+=(--ServerApp.ip=127.0.0.1)
fi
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
