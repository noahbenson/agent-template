# Apptainer / SLURM runtime

This branch runs the JupyterLab + Claude Code environment under Apptainer on
SLURM nodes where Docker and root access are unavailable. It shares the image
contents, Jupyter/Claude configuration, skills, and host-side UX with the
Docker backend, but its security model is materially weaker.

## Read this first

**Apptainer is not a security boundary against malicious code run as your
user.** A container process runs with your host UID and the shared kernel. The
agent can access everything you bind into it, can reach whatever network is
available, and can persist code in `/work` that you might later execute on the
host. Apptainer protects against privilege escalation through the image; it
does not protect you from an agent you deliberately run.

This branch narrows the runtime as much as practical:

- only explicit bind mounts, with automatic home/CWD/hostfs mounts disabled;
- an isolated network namespace by default;
- the API key held by a host keyproxy process, not the agent environment or
  mounted filesystem;
- a read-only SIF root and no runtime `--fakeroot` or sudo;
- a 0600 Unix socket for Jupyter, forwarded over SSH.

Do not claim Docker-equivalent isolation. If you need a hard boundary, use a
separate VM, a separate host account/UID, or an administrator-managed sandbox.

## Prerequisites

- Apptainer 1.x with unprivileged user namespaces enabled (or a supported
  setuid installation).
- Cluster support for `--no-mount`, `--net --network none`, and `--fakeroot`
  for the cluster-build route. `--nv` if GPUs are requested.
- Host `python3` for keyproxy (stdlib only) and `socat` inside the image.
- A node-local runtime directory. The default is under
  `$SLURM_TMPDIR`, `$TMPDIR`, or `/tmp`; do not put Unix sockets on NFS/Lustre.
- A SIF built for the cluster architecture (for example `linux/amd64`) from the
  image (see below).

Run [`probe.sh`](probe.sh) on the target compute node before relying on the
isolated mode.

## Build

### From a Docker image on a Docker host (preferred)

```sh
# On the Docker host
docker save "$(docker compose config --images | grep -E -- '-agent$' | head -1)" \
  -o agent-image.tar

# On a machine with Apptainer (can be the cluster)
apptainer/build.sh --docker-archive agent-image.tar
# build.sh detects OCI vs Docker archive format.
```

Or, where Apptainer can access the local Docker daemon:

```sh
apptainer/build.sh --docker-daemon agentproject-template-agent:latest
```

### Build on the cluster with fakeroot

```sh
cd /path/to/repo
APPTAINER_TMPDIR=/local/scratch/$USER apptainer/build.sh --fakeroot
```

Fakeroot builds are not supported on NFS/Lustre/GPFS/PanFS. Build in node-local
scratch and write only `apptainer/agent.sif` to shared storage. This route
replicates more of the Dockerfile in `apptainer/agent.def`; keep that
definition in sync with the Dockerfile.

The generated `apptainer/agent.sif` is not tracked by git. `bin/agent-start
--build` calls `apptainer/build.sh` (Docker daemon if available, otherwise
fakeroot); use the explicit build commands above if you need a particular route.

## Configure

Start from `.env.example` and set at least:

```sh
AGENT_RUNTIME=apptainer
AGENT_PORT=sock
AGENT_APPTAINER_NETWORK=isolated
AGENT_APPTAINER_IMAGE=apptainer/agent.sif
```

The default runtime directory is node-local and is printed by `agent-start`.
Override it if necessary:

```sh
AGENT_APPTAINER_RUNTIME_DIR=/local/scratch/$USER/agent-$USER
```

`AGENT_APPTAINER_NV=auto|1|0` controls `--nv`. `AGENT_APPTAINER_INSTANCE`
overrides the generated project-scoped instance name.

### Storage

`/work` is for documents and user-viewed products only. Do not put datasets,
logs, caches, or intermediate data there; `/work` is shared I/O and should not
sustain large reads or writes.

| Path | Default host source | Access | Lifetime |
|---|---|---|---|
| `/cache` | `AGENT_APPTAINER_CACHE_DIR`, else runtime `cache/` | rw | node-local, transient |
| `/store` | `AGENT_APPTAINER_STORE_DIR`, else runtime `store/` | rw | node-local, transient by default |
| `/data` | `AGENT_APPTAINER_DATA_DIR` when set | ro | user-managed |
| `/references` | `AGENT_APPTAINER_REFERENCES_DIR`, else `references/` | ro | user-managed |

The default cache and store are under the node-local runtime directory and are
removed when the allocation ends. Set `AGENT_APPTAINER_STORE_DIR` to a durable
project filesystem for long-term results, and `AGENT_APPTAINER_CACHE_DIR` to a
fast scratch filesystem if the default is unsuitable. `/data` is optional and
read-only; `/references` is read-only and defaults to the repository's
`references/` directory. The SIF contains empty targets for all four paths.

The image includes `pdftotext` and `pdfinfo` from `poppler-utils`, plus `pypdf`,
for PDF references.

## Run

Run inside a SLURM allocation (`salloc`/`srun` or a batch job) on the compute
node. This branch does not submit or manage SLURM jobs.

```sh
bin/agent-start
```

`agent-start`:

1. starts a host keyproxy on a node-local 0600 Unix socket;
2. writes a sanitized runtime environment (no API key);
3. starts an Apptainer instance with explicit binds, isolated networking, and
   a private PID/IPC/UTS environment;
4. waits for Jupyter and prints the absolute Unix-socket path and SSH
   forwarding instructions.

Useful commands:

```sh
bin/agent-status
bin/agent-stop
bin/agent-claude
bin/agent-exec bash
```

The instance and keyproxy live for the SLURM allocation. Keep the allocation
alive while using them.

Isolated networking means the agent has no direct internet: pip/conda installs,
git push/fetch, remote data downloads, and Emacs package refreshes are
unavailable (`AGENT_OFFLINE=1`). The keyproxy is the only outbound channel.
Use the base environment or a prebuilt project environment under `/work`.

## Socket forwarding

The printed socket is node-local. SSH to the compute node (or use a jump host)
and forward it exactly like Docker socket mode:

```sh
ssh -L 8888:/absolute/node-local/path/sock/0 user@compute-node
```

Then open `http://localhost:8888`. The socket is mode 0600 and Jupyter token
authentication is disabled in socket mode.

## Mounts and runtime

Only these paths are bound into the instance:

| Host path | Container path | Access |
|---|---|---|
| `work/` | `/work` | rw |
| `AGENT_APPTAINER_CACHE_DIR` or runtime `cache/` | `/cache` | rw |
| `AGENT_APPTAINER_STORE_DIR` or runtime `store/` | `/store` | rw |
| `AGENT_APPTAINER_DATA_DIR` (optional) | `/data` | ro |
| `AGENT_APPTAINER_REFERENCES_DIR` or `references/` | `/references` | ro |
| `sessions/` | `/sessions` | rw |
| `sessions/home/` | `/home/agent` | rw |
| runtime `sock/` | `/sock` | rw |
| runtime `keyproxy/` | `/run/keyproxy` | rw |
| `CLAUDE.md` | `/agent/CLAUDE.md` | ro |
| `skills/` | `/agent/skills` | ro |
| `jupyter/managed-settings.json` | `/etc/claude-code/managed-settings.json` | ro |
| `.git/modules/` | `/.git/modules` | ro |

The outer repository root, `.env`, `.git`, and the host home are never bound;
only the explicit `references/` and `jupyter/managed-settings.json` subpaths are
exposed, read-only. The instance uses `--containall`, `--cleanenv`, `--no-mount
home,cwd,hostfs`, an isolated network (`--net --network none`), and
`--no-privs` when supported. The SIF root is read-only. `/proc`, `/sys`,
`/dev`, `/tmp`, and `/dev/shm` are provided by Apptainer's contained runtime;
verify `/dev/shm` size for large PyTorch/MPI workloads.

## Keyproxy and limitations

`proxy/keyproxy.py` runs as a host process and reads `.env` directly. It
listens only on a node-local Unix socket and never exposes the key in the
agent environment or bound files. A `socat` relay inside the instance exposes
`http://127.0.0.1:${KEYPROXY_PORT}` to Claude.

This is **not** a hard key boundary:

- the agent and keyproxy share your UID;
- the agent's `--containall` PID namespace is essential—without it, same-UID
  `/proc/<pid>/root`, `/proc/<pid>/mem`, and ptrace can reach the host process;
- a malicious agent can kill or interfere with the keyproxy, access any
  mistakenly bound path, or write host-executed hooks/`sitecustomize.py` into
  `/work`;
- kernel/user-namespace exploits remain possible.

The keyproxy protects against accidental key exposure and narrows the attack
surface; it does not make a malicious same-UID agent safe.

## Claude Code theme

The shared image and entrypoint select the custom High Contrast Black Claude
Code theme (`jupyter/themes/high-contrast-black.json`) with a black terminal
background. The theme file is copied into the Apptainer `CLAUDE_CONFIG_DIR`,
and Claude launcher URLs pass the black high-contrast xterm palette to ttyd.
Existing custom or light Claude themes are preserved.

## Security comparison

| Control | Docker backend | Apptainer backend |
|---|---|---|
| UID | container user `jovyan` (uid 1000) | invoking host UID |
| Kernel | shared | shared |
| Filesystem | Docker mount namespace + selected binds | `--containall` + explicit binds; automatic home/CWD/hostfs disabled |
| Root | no sudo/setuid; `no-new-privileges` | SIF `nosuid`/`PR_NO_NEW_PRIVS`; no runtime fakeroot |
| Network | private Compose network; Jupyter published only on host loopback | isolated netns; Jupyter Unix socket only in isolated mode |
| Key | separate keyproxy container; no published port | host keyproxy on node-local 0600 Unix socket |
| PID/IPC | container namespaces | `--containall` namespaces |
| CPU/memory | Compose limits if configured; host | SLURM job cgroup |
| Root filesystem | Docker writable container layer (read-only where configured) | read-only SIF; writable only bound paths |
| Isolation guarantee | container boundary (still shared kernel) | not a security boundary; same user can reach host resources |

Known weaker areas:

- Same-UID process access and shared kernel.
- Host `/proc`/`sysfs` surfaces if containment is misconfigured.
- Host `/dev/shm`/`/tmp` if private mounts are not used.
- SLURM nodes are multi-tenant; socket permissions protect other users, not
  the same UID.
- Apptainer does not provide cgroup limits itself; rely on SLURM.
- The host-network fallback exposes an unauthenticated keyproxy TCP port on
  host loopback; other local users could use it. Keep isolated networking.
- No equivalent to every Docker `security_opt`/capability drop.
- Apptainer configuration differs by site; always verify with `probe.sh`.

## Troubleshooting

- **`--net --network none` fails:** rootless Apptainer network support is
  site-dependent. Probe it. If unavailable, use `AGENT_APPTAINER_NETWORK=host`
  only with the documented weaker security model.
- **SIF missing or wrong architecture:** rebuild on/for the cluster
  architecture; `apptainer inspect`.
- **Keyproxy unhealthy:** read the printed keyproxy log; check `.env` mode 600
  and `ANTHROPIC_API_KEY`.
- **Jupyter socket missing:** use a node-local runtime directory; NFS/Lustre
  generally cannot host Unix sockets.
- **Jupyter start fails:** inspect `apptainer instance list --logs`; the
  docker-stacks `start.sh` may assume the image UID/home. The shared entrypoint
  stages Emacs/Jupyter settings into the bound `HOME`.
- **GPU not visible:** pass `AGENT_APPTAINER_NV=1`; `--cleanenv` means
  `CUDA_VISIBLE_DEVICES` is passed explicitly by `agent-start`.
- **Instance disappears:** an instance may be tied to the SLURM step that
  launched it. Keep the allocation/step alive; use `apptainer instance stop`
  and check logs.
- **Compute node has no egress:** run keyproxy on a node with network access
  and forward its endpoint as site policy allows.
