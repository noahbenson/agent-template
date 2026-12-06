#!/usr/bin/env bash
# Read-only feature probe for the target Apptainer/SLURM node.
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sif="${AGENT_APPTAINER_IMAGE:-${here}/apptainer/agent.sif}"
runtime_dir="${AGENT_APPTAINER_RUNTIME_DIR:-${SLURM_TMPDIR:-${TMPDIR:-/tmp}}/agent-probe-${USER:-$(id -un)}}"

check() {
    local label="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        echo "ok   ${label}"
    else
        echo "FAIL ${label}"
    fi
}

echo "Apptainer probe"
apptainer --version 2>&1 | sed 's/^/     /'
echo "user: $(id -un) uid=$(id -u)"
command -v apptainer || echo "apptainer not on PATH"
command -v python3 || echo "python3 not on PATH"
command -v socat || echo "socat not on PATH"

for flag in --containall --cleanenv --no-home --no-mount --no-privs --net --network --nv; do
    if apptainer exec --help 2>&1 | grep -q -- "${flag}"; then
        echo "ok   exec ${flag}"
    else
        echo "FAIL exec ${flag}"
    fi
done
for flag in --containall --cleanenv --no-home --no-mount --no-privs --net --network --nv --pid-file; do
    if apptainer instance start --help 2>&1 | grep -q -- "${flag}"; then
        echo "ok   instance ${flag}"
    else
        echo "FAIL instance ${flag}"
    fi
done
if apptainer build --help 2>&1 | grep -q -- "--fakeroot"; then
    echo "ok   build --fakeroot"
else
    echo "FAIL build --fakeroot"
fi

sysctl user.max_user_namespaces 2>/dev/null || true
sysctl kernel.unprivileged_userns_clone 2>/dev/null || true
sysctl kernel.apparmor_restrict_unprivileged_userns 2>/dev/null || true
sysctl kernel.yama.ptrace_scope 2>/dev/null || true
command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi -L || true

mkdir -p "${runtime_dir}"
chmod 700 "${runtime_dir}"
python3 - "${runtime_dir}/probe.sock" <<'PY'
import socket
import sys
path = sys.argv[1]
try:
    socket.socket(socket.AF_UNIX, socket.SOCK_STREAM).bind(path)
except OSError as exc:
    print(f"FAIL unix socket in runtime dir: {exc}")
    raise SystemExit(1)
else:
    print("ok   unix socket in runtime dir")
PY
rm -f "${runtime_dir}/probe.sock"

if [ -f "${sif}" ]; then
    echo "SIF: ${sif}"
    apptainer inspect "${sif}" 2>/dev/null | head -20
    check "exec --containall --no-mount home,cwd,hostfs" \
        apptainer exec --containall --cleanenv --no-mount home,cwd,hostfs "${sif}" true
    check "exec --no-privs" apptainer exec --no-privs "${sif}" true
    check "exec --net --network none" \
        apptainer exec --net --network none "${sif}" true
    if command -v nvidia-smi >/dev/null 2>&1; then
        check "exec --nv" apptainer exec --nv "${sif}" nvidia-smi -L
    fi
else
    echo "SIF not present; runtime checks skipped: ${sif}"
fi
