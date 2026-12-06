# `sock/` — Jupyter Unix socket

This directory is mounted at `/sock` in the Docker container. When
`AGENT_PORT=sock`, Jupyter listens on `sock/0`. No TCP port is published.
The Apptainer runtime uses a node-local runtime directory instead and prints
the absolute socket path; see [`../apptainer/README.md`](../apptainer/README.md).

- `sock/0` is created at container startup and is ignored by git; only this
  README is tracked.
- Any existing `sock/0` is deleted when a container starts, so only one
  container may use this directory at a time.
- The socket is created with mode `0600`; its owner and the forwarding process
  must have access to it. On Linux the container runs as uid 1000; match the
  host uid to that value (or forward as root). Do not make `sock/`
  world-writable.
- Sock mode disables Jupyter token and password authentication. The socket is
  the security boundary; do not expose a forwarder on a public interface.
- Unix sockets in bind-mounted directories are reliable on native Linux.
  Some Docker Desktop versions cannot create or chmod socket files in bind
  mounts; use sock mode on the target Linux server. A Jupyter log containing
  `OSError: [Errno 22] Invalid argument` on `/sock/0` indicates that Docker
  Desktop limitation.

## Forwarding from an existing SSH session

From an interactive SSH session to the machine running the container:

1. Press Enter, then type `~C`.
2. At the `ssh>` prompt, paste the line printed by `bin/agent-start`:
   ```text
   -L 8888:/absolute/path/to/sock/0
   ```
3. Open `http://localhost:8888` in a browser.

Change the local port `8888` if it is already in use on the client.

If the `ssh>` prompt shows `^[[200~`/`^[[201~` or similar around the pasted
line, your terminal is using bracketed paste. Those markers come from the
terminal, not from the path or `agent-start` output. Disable bracketed paste or
use the terminal’s “Paste as Plain Text” command. Alternatively, connect with
`ssh -L 8888:/absolute/path/to/sock/0 user@host` instead of using `~C`.
