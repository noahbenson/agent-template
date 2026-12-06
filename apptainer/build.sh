#!/usr/bin/env bash
# Build the Apptainer SIF from a Docker image or a fakeroot definition.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${here}"

base_sif="${here}/apptainer/agent-base.sif"
sif="${here}/apptainer/agent.sif"
mode="auto"
image=""
archive=""

usage() {
    cat <<EOF
Usage: apptainer/build.sh [--docker-daemon IMAGE | --docker-archive TAR | --fakeroot]

Default: use a local Docker image if available, otherwise build with --fakeroot.
The final SIF is ${sif}.
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --docker-daemon)
            mode="daemon"
            image="${2:?missing image}"
            shift 2
            ;;
        --docker-archive)
            mode="archive"
            archive="${2:?missing archive}"
            shift 2
            ;;
        --fakeroot)
            mode="fakeroot"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown argument: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

if [ "${mode}" = "auto" ]; then
    if command -v docker >/dev/null 2>&1; then
        mode="daemon"
    else
        mode="fakeroot"
    fi
fi

if ! command -v apptainer >/dev/null 2>&1; then
    echo "Error: apptainer is not installed or not on PATH." >&2
    exit 1
fi

case "${mode}" in
    daemon)
        if [ -z "${image}" ]; then
            image="$(docker compose config --images 2>/dev/null | grep -E -- '-agent$' | head -n 1 || true)"
        fi
        if [ -z "${image}" ]; then
            echo "Error: could not determine the agent image; pass --docker-daemon IMAGE." >&2
            exit 1
        fi
        apptainer build --force "${base_sif}" "docker-daemon://${image}"
        ( cd "${here}/apptainer" && apptainer build --force "${sif}" runtime.def )
        ;;
    archive)
        if [ ! -f "${archive}" ]; then
            echo "Error: archive not found: ${archive}" >&2
            exit 1
        fi
        if tar -tf "${archive}" 2>/dev/null | grep -qx 'oci-layout'; then
            apptainer build --force "${base_sif}" "oci-archive:${archive}"
        else
            apptainer build --force "${base_sif}" "docker-archive:${archive}"
        fi
        ( cd "${here}/apptainer" && apptainer build --force "${sif}" runtime.def )
        ;;
    fakeroot)
        apptainer build --fakeroot --force "${sif}" apptainer/agent.def
        ;;
    *)
        echo "Error: unknown build mode: ${mode}" >&2
        exit 2
        ;;
esac

apptainer inspect "${sif}" >/dev/null
echo "Built ${sif}"
