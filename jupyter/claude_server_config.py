# Serve writable ttyd terminals that run `claude` as named Jupyter servers.
# jupyter-server-proxy renders `claude` in a JupyterLab tab and
# `claude-window` in a new browser tab; Notebook 7 uses only `claude` in its
# New menu and always opens a new browser tab. This file is appended to
# /etc/jupyter/jupyter_server_config.py at build time, where the Jupyter config
# context provides `c`.
import os

_ui = os.environ.get("AGENT_UI", "lab").strip().lower()
if _ui not in {"lab", "notebook"}:
    _ui = "lab"

_servers = {
    "claude": {
        "command": [
            "/usr/local/bin/claude-terminal.sh",
            "{port}",
            "{base_url}",
            "claude",
        ],
        "launcher_entry": {
            "enabled": _ui == "notebook",
            "title": (
                "Claude Code (JupyterLab Tab)"
                if _ui == "lab"
                else "Claude Code (New Tab)"
            ),
            "category": "Agent",
            "icon_path": "/usr/local/share/agent/claude-icon.svg",
        },
        "new_browser_tab": _ui != "lab",
        "timeout": 30,
        "absolute_url": True,
    }
}

if _ui == "lab":
    _servers["claude-window"] = {
        "command": [
            "/usr/local/bin/claude-terminal.sh",
            "{port}",
            "{base_url}",
            "claude-window",
        ],
        "launcher_entry": {
            "enabled": False,
            "title": "Claude Code (New Window)",
            "category": "Agent",
            "icon_path": "/usr/local/share/agent/claude-icon.svg",
        },
        "new_browser_tab": True,
        "timeout": 30,
        "absolute_url": True,
    }

c.ServerProxy.servers = _servers
