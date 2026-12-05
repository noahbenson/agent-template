# Serve a writable ttyd terminal that runs `claude` as a named Jupyter server.
# This file is appended to /etc/jupyter/jupyter_server_config.py at build time,
# where the Jupyter config context provides `c`.
c.ServerProxy.servers = {
    "claude": {
        "command": ["/usr/local/bin/claude-terminal.sh", "{port}", "{base_url}"],
        "launcher_entry": {
            "enabled": True,
            "title": "Claude Code (New Window)",
            "category": "Agent",
        },
        "timeout": 30,
        "absolute_url": True,
    }
}
