# Agent project template

A template for a scientific coding project developed by a researcher together
with Claude Code. It runs JupyterLab and Claude Code in a container built from
`quay.io/jupyter/pytorch-notebook:python-3.13`, keeps the API key out of the
agent's container, and persists Claude session history in the outer repository
for handoff.

## Quick start

1. Create a new repository from this template and clone it. The clone is the
   **outer** repository (`agentproject-<name>`); it owns the Docker
   configuration, credentials, sessions, skills, and instructions.
2. Add the project under `work/`. The usual case is a git submodule:

   ```sh
   git submodule add <project-url> work/<name>
   git commit -m "Add <name> as a work submodule"
   ```

   You can also put several repositories under `work/`, or loose files, or
   nothing. See [`work/README.md`](work/README.md).
3. Create `.env`, fill in your Fireworks key and a Jupyter token, and make it
   private:

   ```sh
   cp .env.example .env
   python3 -c 'import secrets; print(secrets.token_hex(24))'  # JUPYTER_TOKEN
   # edit .env: set ANTHROPIC_API_KEY (Fireworks), JUPYTER_TOKEN, model if needed
   chmod 600 .env
   ```

4. Start it:

   ```sh
   bin/agent-start
   # or: docker compose up -d
   ```

5. Open the printed JupyterLab URL, then click **Claude Code** in the launcher
   (or open a terminal and run `claude`).

## Layout

```text
.
├── .env                  # private: Fireworks key, model, ports, git identity, token
├── .env.example
├── CLAUDE.md             # template instructions copied into the container
├── Dockerfile
├── docker-compose.yml
├── bin/                  # agent-start, agent-stop, agent-status, agent-exec, agent-claude
├── jupyter/              # entrypoint, launcher, Emacs and terminal settings
├── proxy/                # keyproxy: the only component that holds the key
├── skills/               # Claude Code skills copied into the session dir
├── sessions/             # persistent Claude transcripts/config (user commits)
└── work/                 # mounted at /work; project repositories live here
```

## Configuration

All user-facing settings live in `.env`; `.env.example` documents every
variable.

| Variable | Default | Purpose |
|---|---|---|
| `ANTHROPIC_API_KEY` | — | Fireworks key. Read only by `keyproxy`; never passed to the agent. |
| `JUPYTER_TOKEN` | — | JupyterLab login token. |
| `CLAUDE_MODEL` | `accounts/fireworks/models/deepseek-v4p1-flash-1017` | Model name sent to Fireworks. |
| `CLAUDE_MODEL_NAME` | `DeepSeek V4.1 Flash` | Human-readable model label. |
| `CLAUDE_CODE_MAX_CONTEXT_TOKENS` | `200000` | Context window advertised to Claude Code. |
| `ANTHROPIC_UPSTREAM` | `https://api.fireworks.ai/inference` | Anthropic-compatible endpoint used by `keyproxy`. |
| `AGENT_PORT` | `8888` | JupyterLab port, inside the container and published on `127.0.0.1` (use >= 1024). |
| `KEYPROXY_PORT` | `4141` | Internal keyproxy port on the Compose network; not published to the host. |
| `GIT_AUTHOR_NAME` / `GIT_AUTHOR_EMAIL` | `Agent` / `agent@localhost` | Author identity for commits made in the container. |
| `GIT_COMMITTER_NAME` / `GIT_COMMITTER_EMAIL` | blank | Committer identity; blank falls back to the author values. |
| `BASE_IMAGE` | CPU `python-3.13` | Optional base-image override (for example CUDA); rebuild after changing. |
| `CLAUDE_CODE_VERSION` | `latest` | Optional Claude Code npm version pin; rebuild after changing. |

**Keyproxy port.** `keyproxy` deliberately has no `ports:` mapping. `expose`
only makes `KEYPROXY_PORT` reachable on the project's Compose network, so there
is no `localhost:4141` host port. The agent's `ANTHROPIC_BASE_URL` follows
`KEYPROXY_PORT` automatically. On Linux, the host can sometimes route directly
to container bridge IPs; if that matters for your threat model, add a host
firewall rule. On Docker Desktop (macOS/Windows), container IPs are not exposed
to the host.

`docker compose config` expands `.env`; avoid sharing its output.

## Security model

- **The agent never sees the API key.** The `keyproxy` Compose service mounts
  `.env` at `/root/envfile`, reads `ANTHROPIC_API_KEY`, and injects
  `Authorization: Bearer <key>` into requests. The `agent` container talks to
  the internal keyproxy URL (`http://keyproxy:<KEYPROXY_PORT>`) with a
  placeholder token; it receives no key env var and has no key file. The proxy
  has no published port, no Docker socket, a read-only root filesystem, all
  capabilities dropped, and `no-new-privileges`.
- **No sudo or privilege escalation.** The image removes any jovyan sudoers
  entry, disables the setuid bit on `sudo`, and Compose sets
  `no-new-privileges:true` on the agent. Running as a non-root user, the agent
  cannot become root inside the container.
- **The outer repository is not mounted.** The agent sees `work/` (as `/work`),
  `sessions/` (as `/sessions`), submodule git metadata (as `/.git/modules`),
  and read-only copies of `CLAUDE.md`/`skills/` (as `/agent`). It does not see
  `.env` or the rest of the outer repository.
- **Jupyter is published only on localhost** (`127.0.0.1`) and protected by
  `JUPYTER_TOKEN`.

Do not run `docker compose config` in a context where its output (which
expands `.env`) will be shared.

## Git inside `/work`

Only `work/` is mounted. A submodule normally keeps its git metadata in the
outer repository's `.git/modules/` and writes a `.git` file such as
`gitdir: ../../.git/modules/<name>`. Compose mounts `./.git/modules` at
`/.git/modules`, so that pointer resolves and git works normally inside the
container: `status`, `diff`, `log`, `add`, `commit`, and so on. No wrapper or
special command is needed.

What you do on the host:

1. Create `.env` (one-time).
2. `git submodule add <url> work/<name>` (normal).
3. `bin/agent-start` or `docker compose up`.

If `work/` has no submodule, `.git/modules` may not exist; `bin/agent-start`
creates it. A direct `docker compose up` without it fails rather than creating
a root-owned directory; run `mkdir -p .git/modules` first.

The mount exposes only submodule gitdirs, not the outer repository's main
`.git`. The container sets `safe.directory=*` (a single-user sandbox) and uses
the `GIT_AUTHOR_*` / `GIT_COMMITTER_*` values from `.env` (committer falls back
to author when blank), so commits work even when bind-mount ownership differs.
Push credentials are not mounted; commit in the container, push on the host, or
explicitly mount an SSH agent. See [`work/README.md`](work/README.md).

## Sessions and handoff

Claude Code uses `CLAUDE_CONFIG_DIR=/sessions/claude`, so transcripts land in
`sessions/claude/projects/-work/<session-id>.jsonl`. The user commits session
files in the outer repository; the agent is instructed not to manage them.
`claude --resume` continues a previous session. `.gitattributes` uses
`merge=union` for transcripts to make concurrent appends less painful, but
review handoffs carefully. Transcripts are plaintext and may contain project
data; do not commit secrets. See [`sessions/README.md`](sessions/README.md).

## Instructions and skills

- `CLAUDE.md` is copied to `/sessions/claude/CLAUDE.md` at container start and
  applies in every session. Edit the outer file; restart the container.
- `skills/<name>/SKILL.md` is copied to `/sessions/claude/skills/` at start.
  The included `immlib` skill documents the `immlib`/`pcollections` lazy
  immutable paradigm, workflows, units, and NumPy/PyTorch/pint-tolerant math.
  Add skills in the outer `skills/` directory; restart after adding one.
- `requirements.txt` pins `immlib` and `pcollections` to public 1.x GitHub
  revisions. PyPI still serves the old 0.x releases, which use a different
  (pimms-based) API than the skill and this template target. Adjust the pins
  if you are developing against a local branch.

## Emacs

`emacs-nox` is installed and `jupyter/emacs.el` is copied to `~/.emacs`, so
Emacs works in a JupyterLab terminal as before.

## Base image and GPU

The default is the CPU image:

```text
quay.io/jupyter/pytorch-notebook:python-3.13
```

For CUDA, set `BASE_IMAGE` in `.env`, for example:

```sh
BASE_IMAGE=quay.io/jupyter/pytorch-notebook:cuda12-python-3.13
```

then rebuild with `bin/agent-start --build` (or
`docker compose build --no-cache`).

## Troubleshooting

- **`Missing .env` / key empty.** Copy `.env.example`, add the Fireworks key,
  `chmod 600 .env`.
- **Mount error for `.git/modules`.** Run `bin/agent-start` (it creates the
  directory), or `mkdir -p .git/modules`.
- **Claude Code returns 401/403.** Check the Fireworks key in `.env` and
  whether the model name is valid for your account.
- **Launcher button shows an error.** Check `docker compose logs agent`. The
  named server is served at `/<base_url>claude/`, and ttyd's `--base-path` must
  match it; if you change the server name in
  `jupyter/claude_server_config.py`, update `jupyter/claude-terminal.sh`
  accordingly.
- **Permission errors on bind mounts (Linux).** The container runs as
  `jovyan` (uid 1000). Make `work/`, `sessions/`, and the submodule gitdir
  writable by uid 1000, or run the container with a matching user.
- **Jupyter token.** It is in `.env`; `bin/agent-status` reprints the URL. If
  `JUPYTER_TOKEN` is empty, Jupyter generates a random token at startup; set a
  value in `.env` or read it from `docker compose logs agent`.
