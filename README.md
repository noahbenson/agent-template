# Agent project template

This template sets up a shared workspace for a research project worked on by a
person and an AI coding agent. The person uses JupyterLab in a browser; the
agent uses Claude Code in a terminal inside the same container. Both see the
same project files, the conversation history is saved, and the API key stays
out of the agent's container.

Claude Code is Anthropic's terminal-based coding agent: it reads files, runs
commands, edits code, and makes commits when asked. JupyterLab is a browser
interface for notebooks, files, terminals, and plots.

## Apptainer / SLURM branch

This branch targets Apptainer on SLURM nodes. The default
`AGENT_RUNTIME=apptainer` uses a SIF, isolated networking, a host-side keyproxy
on a Unix socket, and Jupyter socket mode. See
[`apptainer/README.md`](apptainer/README.md) for build, run, forwarding, and
security details.

The Docker instructions below still apply after setting `AGENT_RUNTIME=docker`
and `AGENT_PORT=8888`.

**Security warning:** Apptainer is not a security boundary against malicious
code run as your user. The agent shares your host UID and kernel. This branch
hides the API key from the agent environment and narrows mounts/network, but it
cannot provide Docker-equivalent isolation. Do not treat the Apptainer agent as
safe for untrusted code.

## Outer repository and workspace

The repository created from this template is the **outer repository**. It holds
the environment and the record of the work: the Docker/Apptainer configuration,
`.env`, session history, skills, and agent instructions.

The project itself lives in one or more git repositories under `work/`. The
`work/` directory is not itself a git repository; each project repository is a
subdirectory such as `work/<name>`. The container mounts `work/` as `/work`,
`references/` as `/references` read-only, `sock/` as `/sock`, the session
directory, and the read-only instruction files; `/cache`, `/store`, and `/data`
are separate container storage paths. The rest of the outer repository,
including `.env`, is not mounted. A common setup is one git submodule under
`work/`, but `work/` may hold several repositories and user-viewed documents;
it is not for datasets, logs, or scratch files.

## How it fits together

```text
outer repository
├── .env                    credentials and settings (never committed)
├── work/           ──────► /work        project documents the agent can edit
├── references/     ──────► /references  read-only reference material
├── sock/           ──────► /sock        JupyterLab Unix socket (sock mode)
├── sessions/       ──────► /sessions    transcripts and Claude settings
├── CLAUDE.md       ──────► /agent       instructions loaded every session
├── skills/         ──────► /agent       on-demand instructions for Claude
├── proxy/                  keyproxy     holds the API key
└── docker-compose.yml
                                │
                    JupyterLab + Claude Code container
```

The container also has `/cache` (fast transient scratch), `/store` (long-term
project storage), and `/data` (optional read-only input data). They are not
repository directories; see [Storage](#storage).

- **`work/`** — project repositories and user-viewed documents; not datasets,
  logs, caches, or intermediate data.
- **`references/`** — read-only papers, textbooks, and notes. Its contents are
  ignored by git except for its README.
- **`sock/`** — the JupyterLab Unix socket used by Docker socket mode; Apptainer uses a node-local runtime socket and prints its path when `AGENT_PORT=sock`. Only
  its README is tracked.
- **`sessions/`** — Claude Code's transcripts and settings, saved across
  container restarts and available for handoff.
- **`CLAUDE.md`** — project-wide instructions loaded at the start of every
  session.
- **`skills/`** — reusable instructions that Claude loads when a task matches
  them.
- **`keyproxy`** — a separate service that holds the API key and forwards
  requests to the model provider. The agent container never receives the key.

## Storage

`/work` is a slow shared filesystem for documents and products the user opens.
Do not put datasets, model checkpoints, logs, caches, or intermediate data
there, and do not run sustained large reads or writes against it.

| Path | Purpose | Docker default | Apptainer default |
|---|---|---|---|
| `/work` | Project repositories and user-viewed documents | Host `work/`, rw | Host `work/`, rw |
| `/cache` | Fast, transient agent scratch | Container-local, ephemeral | Runtime `cache/`, ephemeral |
| `/store` | Long-term project data, results, and models | Container-local, ephemeral | Runtime `store/`, ephemeral |
| `/data` | Optional input or example data | Empty, read-only | Unmounted; optional read-only |
| `/references` | Papers, textbooks, notes, and other references | Host `references/`, read-only | Host `references/`, read-only |

`/cache` is agent-owned and may be cleared without notice. `/store` is shared
with the user and should be reorganized cautiously. `/data` and `/references`
are never written by the agent.

JupyterLab remains rooted at `/work`, so the other paths are not in its file
browser. Use absolute paths from notebooks and terminals; for example,
`pd.read_parquet("/store/project/results.parquet")` or `cd /cache`.

For Docker, `/cache` and `/store` are writable image directories but disappear
when the container is recreated. Add host volumes in `docker-compose.yml`:

```yaml
      # Fast host scratch.
      - "/absolute/fast/scratch:/cache:z"
      # Durable project storage.
      - "/absolute/project/store:/store:z"
      # Optional read-only input data.
      - "/absolute/input/data:/data:ro,z"
```

For Apptainer, `/cache` and `/store` default to node-local runtime directories
and disappear when the allocation ends. Set `AGENT_APPTAINER_CACHE_DIR`,
`AGENT_APPTAINER_STORE_DIR`, `AGENT_APPTAINER_DATA_DIR`, or
`AGENT_APPTAINER_REFERENCES_DIR` for external paths. See
[`apptainer/README.md`](apptainer/README.md#storage).

Create host directories before mounting them. Compose may create a missing
bind source as a root-owned directory. The default
`./references:/references:ro,z` source can be replaced with an external
read-only directory.

The image includes `pdftotext` and `pdfinfo` from `poppler-utils`, plus `pypdf`,
for working with PDF references.

## Cost estimates

Claude Code reports its own local estimate in `/cost`, the status line, and
`total_cost_usd`; it is not a Fireworks invoice. Claude Code only honors
`modelPricing` from managed settings, so the template stores it in
`jupyter/managed-settings.json`, mounted read-only at
`/etc/claude-code/managed-settings.json`, and bakes it into the image. It is
configured for the default Fireworks model, DeepSeek V4.1 Flash 1017, using
Fireworks Standard rates from [fireworks.ai/pricing](https://fireworks.ai/pricing):

- input: $0.30 per million tokens;
- output: $1.20 per million tokens;
- cached input: $0.006 per million tokens;
- cache writes: no fee.

If you change `CLAUDE_MODEL` or use a different Fireworks pricing tier, update
`jupyter/managed-settings.json` to match. Existing sessions may retain
estimates computed before a pricing change; Fireworks billing remains
authoritative.

## Requirements

- Docker Desktop (macOS or Windows) or Docker Engine with Compose v2 (Linux)
- Git
- A Fireworks API key, or another Anthropic-compatible endpoint
- Python 3 or OpenSSL to generate a Jupyter token (optional; you can invent
  any random token)

You do not need to install Python, Jupyter, PyTorch, or the project's
dependencies on the host.

## Quick start

1. Create a repository from this template and clone it.

2. Add the project under `work/`. The usual case is a git submodule:

   ```sh
   git submodule add <project-url> work/<name>
   git commit -m "Add <name> as a work submodule"
   ```

   A submodule is a repository nested inside another repository; the outer
   repository records which commit of the project it uses. You can also clone
   a repository directly into `work/<name>`, put several repositories there,
   or use loose files. See [`work/README.md`](work/README.md).

3. Create `.env`, set the required values, and make it private:

   ```sh
   cp .env.example .env
   python3 -c 'import secrets; print(secrets.token_hex(24))'  # JUPYTER_TOKEN
   # edit .env: set ANTHROPIC_API_KEY and JUPYTER_TOKEN
   # optionally set AGENT_TITLE to the project name
   chmod 600 .env
   ```

   `.env.example` documents every available setting. At minimum, set
   `ANTHROPIC_API_KEY` to your Fireworks key. Set `JUPYTER_TOKEN` for TCP
   mode; it is ignored in sock mode.

4. Start the environment:

   ```sh
   bin/agent-start
   ```

   The first start builds the image; later starts reuse it. `agent-start`
   prints the Jupyter URL and login token, or the Unix socket forwarding
   instructions in sock mode. Always use `bin/agent-start`: plain `docker compose up` cannot
   choose between TCP and socket mode and exits with instructions.

5. Open the printed URL and use Jupyter. In sock mode, follow the printed
   SSH forwarding instructions first. In the launcher:
   - **Claude Code (JupyterLab Tab)** opens the Claude terminal UI in a
     JupyterLab tab.
   - **Claude Code (New Window)** opens the same UI in a new browser tab.

   Claude runs in a named `screen` session and starts automatically without
   screen's startup prompt. Closing the JupyterLab tab or the browser window
   detaches it; reopening the same launcher reattaches to the running instance.
   Exiting Claude with `/exit` ends the session, so the next launch starts a
   fresh one. The new-window launcher behaves the same way.

   On macOS, Option is treated as the Meta key in both Claude terminal views
   and the JupyterLab terminal, so Option-B/Option-F navigate by word.

   You can also open any Jupyter terminal and run `claude`. The terminal
   launcher command remains available in the command palette as a fallback;
   it uses `exec claude`, so the terminal tab closes when Claude exits.

## Everyday use

| Command | What it does |
|---|---|
| `bin/agent-start` | Build if needed, start the containers, and print the Jupyter URL/token or Unix socket forwarding instructions. |
| `bin/agent-status` | Show container status and reprint the connection details. |
| `bin/agent-stop` | Stop and remove the containers. |
| `bin/agent-claude` | Open Claude Code in a terminal in the container. |
| `bin/agent-exec <command>` | Run a command inside the agent container (for example `bin/agent-exec bash`). |

Inside JupyterLab you can browse and edit `work/`, open notebooks, use the
built-in terminal, and run Emacs with `emacs`. `/cache`, `/store`, `/data`, and
`/references` are outside JupyterLab's file browser; use their absolute paths
in notebooks and terminals. See [Storage](#storage).

The launcher groups its entries into three rows:

- **Python** — notebook and console launchers.
- **Agent** — **Claude Code (JupyterLab Tab)** and **Claude Code (New
  Window)**.
- **Other** — the terminal and other tools.

JupyterLab starts with the right sidebar collapsed. Open it from the activity
bar when needed; the installed accessibility checker is still available there.
The Agent entries use the original CC0 terminal/spark icon in
`jupyter/claude-icon.svg`.

Claude Code edits and commits the project under `/work`. The agent is
instructed not to manage the outer repository or `sessions/`. Commit the outer
repository on the host when you want to record session history or template
changes.

### Running several copies

Each clone is a separate Compose project, and its containers use project-scoped
names. Two copies can run at once when they use different `AGENT_PORT` values
(or sock mode) and have distinct directory names. Set `AGENT_TITLE` in `.env`
to distinguish their Jupyter tabs. If two copies have the same directory
basename, set a unique `COMPOSE_PROJECT_NAME` in each `.env`; otherwise Compose
uses the same project name for both. Use the `bin/agent-*` wrappers or Compose
service names rather than fixed container names.

### Jupyter Notebook mode

Set `AGENT_UI=notebook` in `.env` to run Jupyter Notebook 7 instead of
JupyterLab. The tree page opens normally and new notebooks open in new tabs.
The New menu includes **Claude Code (New Tab)**, which opens the ttyd UI in a
new browser tab. The in-tab terminal launcher is JupyterLab-only and is not
shown in Notebook mode.

### High contrast and line numbers

Set `AGENT_JUPYTER_HIGHCONTRAST=1` to start JupyterLab with the
`JupyterLab Dark High Contrast` theme. Code and Markdown cells show line
numbers by default; an explicit user setting of `false` is preserved. When
`AGENT_JUPYTER_HIGHCONTRAST` is unset, the current theme setting is left alone.

### Notebook accessibility

Apologia and diary narratives are exported to a sibling `html/` directory and
audited with the `notebook-a11y` skill. The skill requires meaningful alt text
and captions, one H1 and unskipped headings, high-contrast/colorblind-safe
plots, and no color-only encoding. `AGENT_JUPYTER_HIGHCONTRAST=1` is useful for
checking the rendered theme.

### Claude Code theme

Claude Code uses the custom **High Contrast Black** theme from
`jupyter/themes/high-contrast-black.json`, based on the ANSI palette with a
black terminal background. The entrypoint copies it into
`$CLAUDE_CONFIG_DIR/themes/` and selects it when the session theme is unset,
`dark`, or `auto`; a custom or light theme you selected is preserved. Both ttyd
views use the dark xterm theme, and the JupyterLab terminal uses its black dark
theme.

### Status line

Claude Code shows the current model and estimated session spend in the status
line below the prompt. The template installs `/usr/local/bin/agent-statusline`
and adds a `statusLine` entry to the session settings at startup if none is
configured; an existing custom status line is preserved. The default model label
follows `CLAUDE_MODEL_NAME`. The spend is Claude Code's local estimate, not a
Fireworks invoice.

After changing `Dockerfile`, `requirements.txt`, or a build override, rebuild
with `bin/agent-start --build`. After a separate `docker compose build`,
run `bin/agent-start` to recreate containers when the image changed;
`docker compose restart` reuses the existing containers.

## Configuration

All user-facing settings live in `.env`; `.env.example` documents every
variable.

| Variable | Default | Purpose |
|---|---|---|
| `ANTHROPIC_API_KEY` | — | Fireworks key. Read only by `keyproxy`; never passed to the agent. |
| `JUPYTER_TOKEN` | — | Jupyter login token in TCP mode; ignored in sock mode. |
| `AGENT_TITLE` | `JupyterLab` | Browser tab/application title; set it per project to distinguish Jupyter instances. |
| `AGENT_RUNTIME` | `apptainer` | Host backend: `apptainer` or `docker`. |
| `AGENT_UI` | `lab` | Jupyter frontend: `lab` or `notebook`. |
| `AGENT_JUPYTER_HIGHCONTRAST` | `0` | Use the JupyterLab Dark High Contrast theme when set to `1`. |
| `AGENT_APPTAINER_IMAGE` | `apptainer/agent.sif` | SIF built by `apptainer/build.sh`. |
| `AGENT_APPTAINER_NETWORK` | `isolated` | `isolated` (`--net --network none`) or weaker `host`. |
| `AGENT_APPTAINER_NV` | `auto` | Pass host NVIDIA drivers with `--nv` (`auto`, `1`, or `0`). |
| `AGENT_APPTAINER_RUNTIME_DIR` | node-local temp | Socket/keyproxy/PID/log directory; must support Unix sockets. |
| `AGENT_APPTAINER_INSTANCE` | generated | Apptainer instance name override. |
| `COMPOSE_PROJECT_NAME` | directory basename | Compose project name; set a unique value when two copies have the same directory basename. |
| `CLAUDE_MODEL` | `accounts/fireworks/models/deepseek-v4p1-flash-1017` | Model name sent to Fireworks. |
| `CLAUDE_MODEL_NAME` | `DeepSeek V4.1 Flash` | Human-readable model label. |
| `CLAUDE_CODE_MAX_CONTEXT_TOKENS` | `200000` | Context window advertised to Claude Code. |
| `CLAUDE_CODE_DISABLE_ALTERNATE_SCREEN` | `0` | Set to `1` for the classic Claude terminal renderer with native scrollback; `0` uses fullscreen rendering with a fixed prompt. |
| `ANTHROPIC_UPSTREAM` | `https://api.fireworks.ai/inference` | Anthropic-compatible endpoint used by `keyproxy`. |
| `AGENT_PORT` | `sock` | `sock` for a Unix socket (required by isolated Apptainer), or a host TCP port for Docker/host-network mode. The container Jupyter port is always 8888. |
| `KEYPROXY_PORT` | `4141` | Internal keyproxy port on the Compose network; not published to the host. |
| `GIT_AUTHOR_NAME` / `GIT_AUTHOR_EMAIL` | `Agent` / `agent@localhost` | Author identity for commits made in the container. |
| `GIT_COMMITTER_NAME` / `GIT_COMMITTER_EMAIL` | blank | Committer identity; blank falls back to the author values. |
| `BASE_IMAGE` | CPU `python-3.13` | Optional base-image override (for example CUDA); rebuild after changing. |
| `CLAUDE_CODE_VERSION` | `latest` | Optional Claude Code npm version pin; rebuild after changing. |

Fireworks is the default provider. To use another Anthropic-compatible
endpoint, set `ANTHROPIC_UPSTREAM` and the model variables in `.env`.

**Keyproxy port.** The `keyproxy` service has no `ports:` mapping. Its `expose`
entry makes `KEYPROXY_PORT` reachable only on the project's Compose network, so
there is no `localhost:4141` host port. The agent's `ANTHROPIC_BASE_URL` follows
`KEYPROXY_PORT` automatically. On Linux, the host can sometimes route directly
to container bridge IPs; add a host firewall rule if that matters for your
threat model. On Docker Desktop (macOS and Windows), container IPs are not
exposed to the host.

`docker compose config` expands `.env`; avoid sharing its output.

## Unix socket mode

Set `AGENT_PORT=sock` in `.env` to make Jupyter reachable through a Unix
socket. This is useful on a server where the socket is forwarded to the
connecting user.

Run:

```sh
bin/agent-start
```

In this mode `bin/agent-start` prints the absolute socket path and forwarding
instructions, for example:

```text
JupyterLab Unix socket:
  /path/to/repo/sock/0

To forward it from an existing SSH session:
  1. Press Enter, then type: ~C
  2. At the ssh> prompt, paste:
     -L 8888:/path/to/repo/sock/0
  3. Open: http://localhost:8888

Change the local port 8888 if it is already in use.
```

Some terminals use bracketed paste. If the `ssh>` prompt shows escape markers
around the pasted `-L` line, see the troubleshooting entry below; the markers
come from the terminal, not from the printed path.

In sock mode:

- JupyterLab listens only on `/sock/0`; no TCP port is published.
- Jupyter token and password authentication are disabled. `JUPYTER_TOKEN` is
  ignored; the `0600` socket is the security boundary. On Linux the container
  runs as uid 1000, so the host user and forwarding process must have that uid
  (or run as root); do not make `sock/` world-writable or expose a forwarder
  on a public interface.
- The socket file is `sock/0` on the host, owned by the container user, and is
  ignored by git. Only `sock/README.md` is tracked.
- Any existing `sock/0` is deleted when a container starts, so only one
  container may use this directory at a time.
- Use `bin/agent-start` to start the project. Plain `docker compose up` exits
  with a message because Compose cannot choose TCP vs socket mode from
  `AGENT_PORT`.

Unix sockets in bind-mounted directories are reliable on Linux. Some Docker
Desktop versions cannot create or chmod socket files in bind mounts; use
socket mode on the target Linux server. See [`sock/README.md`](sock/README.md).

## Security model

- **The agent never sees the API key.** The `keyproxy` service mounts `.env` at
  `/root/envfile`, reads `ANTHROPIC_API_KEY`, and injects
  `Authorization: Bearer <key>` into requests. The `agent` container talks to
  the internal keyproxy URL (`http://keyproxy:<KEYPROXY_PORT>`) with a
  placeholder token; it receives no key environment variable and has no key
  file. The proxy has no published port, no Docker socket, a read-only root
  filesystem, all capabilities dropped except `DAC_READ_SEARCH` (needed to read
  the host-owned `.env`), and `no-new-privileges`.
- **No sudo or privilege escalation.** The image has no sudoers entry for
  `jovyan`, the setuid bit on `sudo` is disabled, and Compose sets
  `no-new-privileges:true` on the agent. Running as a non-root user, the agent
  cannot become root inside the container.
- **Only the workspace, references, socket, sessions, instruction files, and
  any explicitly configured storage volumes are mounted.** The agent sees
  `work/` (as `/work`), `references/` read-only (as `/references`), `sock/` (as
  `/sock`), `sessions/` (as `/sessions`), submodule git metadata (as
  `/.git/modules`), read-only copies of `CLAUDE.md` and `skills/` (as
  `/agent`), and read-only managed Claude settings (as
  `/etc/claude-code/managed-settings.json`). If configured, it also sees
  `/cache`, `/store`, and read-only `/data`. It does not see `.env` or the
  rest of the outer repository.
- **Jupyter is published only on localhost** (`127.0.0.1`) in TCP mode and
  protected by `JUPYTER_TOKEN`. In sock mode there is no TCP listener;
  Jupyter authentication is disabled and the `0600` socket plus forwarding
  permissions are the boundary.

### Apptainer security (this branch)

Apptainer runs the agent as the invoking host UID and shares the host kernel;
it is not a security boundary. The Apptainer backend uses
`--containall`, `--cleanenv`, `--no-mount home,cwd,hostfs`, explicit binds, an
isolated network, and a host keyproxy on a 0600 Unix socket. It does not
provide Docker-equivalent isolation, and a same-UID agent can still interfere
with the keyproxy or persist host-executed code under `/work`. See
[`apptainer/README.md`](apptainer/README.md) for the full comparison and
limitations before relying on it.

## Git inside `/work`

A submodule keeps its git metadata in the outer repository's `.git/modules/`
and writes a `.git` file inside the submodule that points to it, for example:

```text
gitdir: ../../.git/modules/<submodule-name>
```

Compose mounts `./.git/modules` at `/.git/modules`, so that pointer resolves
and the submodule's `core.worktree` resolves to `/work/<name>`. `/work` itself
is not a git repository; run git from inside the project subdirectory. Git
discovery is capped at `/work` so the root `.git/modules` mount is not treated
as a parent repository. Git works normally inside the repository: `status`,
`diff`, `log`, `add`, and `commit` need no wrapper or special command.

The mount exposes only submodule git metadata, not the outer repository's main
`.git`. The container sets `safe.directory=*` (it is a single-user sandbox) and
uses the `GIT_AUTHOR_*` and `GIT_COMMITTER_*` values from `.env` (committer
falls back to author when blank), so commits work even when bind-mount
ownership differs.

If `work/` has no submodule, `.git/modules` may not exist. `bin/agent-start`
creates it; a direct `docker compose up` without it fails rather than creating
a root-owned directory, so run `mkdir -p .git/modules` first.

Push credentials are not mounted. Commit inside the container, push from the
host, or explicitly mount an SSH agent socket. Do not copy private keys into
the repository. See [`work/README.md`](work/README.md).

## Sessions and handoff

Claude Code uses `CLAUDE_CONFIG_DIR=/sessions/claude`, so transcripts are
written to `sessions/claude/projects/-work/<session-id>.jsonl`. The outer
repository owns this directory; commit the transcripts when you want to resume
work on another machine or hand it to someone else.

Inside the container:

```sh
claude --resume
claude --resume <session-id>
```

`.gitattributes` marks transcripts with `merge=union`, so concurrent appends
merge instead of conflicting, though the result can be semantically messy.
Review handoffs and prefer separate sessions for parallel work.

Transcripts are plaintext and can contain file contents, command output, and
data. Do not commit secrets. See [`sessions/README.md`](sessions/README.md).

## Instructions, skills, and Emacs

- `CLAUDE.md` is copied to `/sessions/claude/CLAUDE.md` at container start and
  applies in every session. Edit the outer file and restart the container to
  apply changes.
- `skills/<name>/SKILL.md` is copied to `/sessions/claude/skills/` at start.
  The included `scientific-python-coder` skill defines the default workflow for
  scientific Python: risk-scaled numerical verification and provenance,
  explicit units/shapes/dtypes/tolerances, NumPy-style docstrings with type
  hints, immutable and pure-functional design, real citations, and a
  pre-commit review of comments and docstrings. It applies to scripts,
  analysis, tests, and libraries; invoke `immlib` as well when those libraries
  are used.
- The included `immlib` skill covers the `immlib` and `pcollections` lazy
  immutable paradigm, workflows, units, and NumPy/PyTorch/pint-tolerant math.
  Add skills in `skills/` and restart the container.
- The included `code-apologia` skill describes how to write a rigorous,
  line-by-line defense of a project as notebooks under `/work/apologia/`. It
  includes a coverage checker and requires the notebooks and demos to run in the
  base environment.
- The included `diary` skill records the execution of a plan as a chronological
  notebook sequence under `/work/diary/<timestamp>_<plan-slug>/`. It follows the
  apologia's narrative rules, records commands, outputs, conclusions, and plan
  consequences, appends the complete original plan to the index, and requires
  executable plot code to run in the base environment.
- The included `notebook-a11y` skill defines WCAG 2.2 AA authoring, alt text,
  colorblind-safe plotting, heading checks, and the `html/` export/audit
  workflow for apologia and diary narratives.
- `requirements.txt` pins `immlib` and `pcollections` to public 1.x revisions.
  PyPI's default releases use the 0.x API, so the pins are intentional; change
  them if you use a different branch.
- Emacs is installed as `emacs-nox`, and `jupyter/emacs.el` is installed as
  `~/.emacs`. Run `emacs` in a JupyterLab terminal.

## Included software

The base environment includes the scientific stack from `requirements.txt` and
the following development tools:

- `xarray`, `netCDF4`
- `mpi4py` with OpenMPI (`mpirun`, `mpicc`)
- `jax` (CPU wheels)
- `pytest`, `pytest-cov`
- `ruff`, `mypy`
- `uv`, `poetry`, `hatch`
- `gfortran`, `cmake`, `pkg-config`
- `jq`, `fd`, `ripgrep`
- `pdftotext`, `pdfinfo` (`poppler-utils`), and `pypdf` for PDF references
- `screen` for persistent Claude terminal sessions
- Emacs (`emacs-nox`)

For a CUDA base image, install the matching CUDA build of JAX if you need GPU
JAX; the default `jax` install uses CPU wheels.

## Base image and GPU

The default base image is CPU-only:

```text
quay.io/jupyter/pytorch-notebook:python-3.13
```

For CUDA, set `BASE_IMAGE` in `.env`, for example:

```sh
BASE_IMAGE=quay.io/jupyter/pytorch-notebook:cuda12-python-3.13
```

Then rebuild with `bin/agent-start --build` or
`docker compose build --no-cache`.

## Repository layout

| Path | Purpose |
|---|---|
| `.env` | Private credentials and settings; ignored by git. |
| `.env.example` | Documented template for `.env`. |
| `CLAUDE.md` | Instructions loaded into every Claude Code session. |
| `Dockerfile` | Builds the JupyterLab and Claude Code image. |
| `docker-compose.yml` | Defines the agent and keyproxy services. |
| `bin/` | Start, stop, status, exec, and Claude helpers. |
| `jupyter/` | Entrypoint, server-proxy config, launcher extension, Emacs, and terminal settings. |
| `apptainer/` | SIF build definitions, runtime entrypoint, probe, and Apptainer/SLURM documentation. |
| `proxy/` | The keyproxy service that holds the API key. |
| `skills/` | Claude Code skills copied into the session directory. |
| `sessions/` | Persistent transcripts and Claude settings. |
| `references/` | Read-only reference material; contents are ignored by git except the README. |
| `sock/` | JupyterLab Unix socket directory; contents are ignored by git except the README. |
| `work/` | Project repositories and user-viewed documents, mounted at `/work`. |

`cache/`, `store/`, and `data/` are not repository directories. Their container
paths are created by the image and are mounted from the host only when
configured. See [Storage](#storage).

## Troubleshooting

- **`/cache` or `/store` was empty after recreating the container.** Those
  paths are container-local unless you add a volume in `docker-compose.yml`.
  For Apptainer, they default to the node-local runtime directory and vanish
  with the allocation. Set the `AGENT_APPTAINER_*` storage paths for durable
  storage. See [Storage](#storage).
- **Permission denied writing to a mounted `/cache`, `/store`, or `/data`.**
  On Linux, the Docker container runs as uid `1000` (`jovyan`); Apptainer uses
  your host UID. Make an external cache or store directory writable by the
  container user; `/data` is intentionally read-only.
- **`/references` is empty or missing.** Check that the `./references` source
  exists and is mounted at `/references`. The repository tracks only
  `references/README.md`; add reference files on the host.
- **Two copies of the template interfere.** Give each clone a unique directory
  basename or set `COMPOSE_PROJECT_NAME` in its `.env`, and use different
  `AGENT_PORT` values (or sock mode).
- **`dependency failed to start: keyproxy is unhealthy`** or
  **`PermissionError: /root/envfile`.** Run
  `docker compose logs --tail=100 keyproxy`. The most common cause is a missing
  or empty `ANTHROPIC_API_KEY` in `.env`; keyproxy reads the mounted file, not
  your shell environment. On native Linux, the bind-mounted `.env` keeps your
  host UID and `600` mode; the keyproxy keeps `DAC_READ_SEARCH` so root can
  read it. Do not remove that capability unless you change how the key is
  mounted. On SELinux hosts, bind mounts also need the shared `z` label; the
  Compose file includes it, so keep the label if you customize the mounts.
  Rootless Docker, user-namespace remapping, or a root-squashing filesystem
  can also deny access; check `getenforce`, `ls -Z .env`, the file's `stat`,
  and the container's `id`.
- **`Missing .env` or an empty key.** Copy `.env.example`, set
  `ANTHROPIC_API_KEY` and `JUPYTER_TOKEN`, and run `chmod 600 .env`.
- **`git -C /work status` says “not a git repository.”** This is expected.
  `/work` is a container for project repositories; run git inside
  `/work/<name>`. Git discovery is capped at `/work`, so the root
  `.git/modules` mount is not treated as a parent repository.
- **Mount error for `.git/modules`.** Run `bin/agent-start`, which creates the
  directory, or run `mkdir -p .git/modules` before `bin/agent-start`.
- **`docker compose up` exits with a message about `bin/agent-start`.** This is
  intentional: plain Compose cannot choose TCP vs socket mode from
  `AGENT_PORT`. Use `bin/agent-start`. `docker compose ps`, `logs`, and
  `down` still work directly.
- **Pasting the socket `-L` line into the `ssh>` prompt inserts
  `^[[200~`/`^[[201~` or similar.** These are bracketed-paste markers added by
  the terminal on paste; they are not part of the path or `agent-start` output.
  Disable bracketed paste in the terminal profile or use its “Paste as Plain
  Text” command. Alternatively, connect with
  `ssh -L 8888:/absolute/path/to/sock/0 user@host` instead of using `~C`; the
  absolute path is on the SSH server.
- **Sock mode: `sock/0` is missing or unusable.** Check
  `docker compose logs agent` and `ls -l sock/0`. The container user must be
  able to create the socket in `sock/`, and your forwarding process must be
  able to open it. Unix sockets in bind mounts are reliable on Linux; Docker
  Desktop may not expose them to the host.
- **Sock mode: Jupyter logs `OSError: [Errno 22] Invalid argument` on
  `/sock/0`.** This is a Docker Desktop limitation in chmod on socket files
  inside bind mounts. Use native Linux, or a Docker Desktop version where this
  is fixed.
- **Claude Code returns 401 or 403.** Check the Fireworks key in `.env` and
  whether the model name is valid for your account.
- **A Claude launcher shows an error.** Check `docker compose logs agent`.
  JupyterLab Tab serves `/claude/`; New Window serves `/claude-window/`.
  ttyd's `--base-path` must match the server name. If you change a name in
  `jupyter/claude_server_config.py`, update `jupyter/claude-terminal.sh` too.
  If the embedded tab is blocked by the browser, use the New Window entry or
  the terminal fallback in the command palette.
- **Permission errors on bind mounts (Linux).** The container runs as
  `jovyan` (uid 1000). Make `work/`, `sessions/`, and the submodule gitdir
  writable by uid 1000, or run the container with a matching user.
- **Jupyter token.** In TCP mode the token is in `.env`; `bin/agent-status`
  reprints the URL. If `JUPYTER_TOKEN` is empty, Jupyter generates a random
  token at startup; set a value in `.env` or read it from
  `docker compose logs agent`. In sock mode the token is ignored and
  authentication is disabled.
