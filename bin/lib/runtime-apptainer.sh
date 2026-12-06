#!/usr/bin/env bash
# --
# Edits have been made by the LLM since the last human review:
#   - storage settings and bind mounts
#   - runtime directory preparation
#   - managed Claude settings bind
# Apptainer runtime backend: isolated network, Unix-socket keyproxy, instance.

apptainer_settings() {
    local slug hash base
    slug="$(basename "${here}" | tr -cs 'A-Za-z0-9_-' '-' | sed 's/^-*//;s/-*$//')"
    hash="$(printf '%s' "${here}" | cksum | awk '{print $1}')"
    APPTAINER_INSTANCE="${AGENT_APPTAINER_INSTANCE:-$(env_value AGENT_APPTAINER_INSTANCE)}"
    APPTAINER_INSTANCE="${APPTAINER_INSTANCE:-agent-${USER:-$(id -un)}-${slug}-${hash}}"
    base="${SLURM_TMPDIR:-${TMPDIR:-/tmp}}"
    APPTAINER_RUNTIME_DIR="${AGENT_APPTAINER_RUNTIME_DIR:-$(env_value AGENT_APPTAINER_RUNTIME_DIR)}"
    APPTAINER_RUNTIME_DIR="${APPTAINER_RUNTIME_DIR:-${base}/agent-${USER:-$(id -un)}-${slug}-${hash}}"
    APPTAINER_IMAGE="${AGENT_APPTAINER_IMAGE:-$(env_value AGENT_APPTAINER_IMAGE)}"
    APPTAINER_IMAGE="${APPTAINER_IMAGE:-apptainer/agent.sif}"
    case "${APPTAINER_IMAGE}" in
        /*) ;;
        *) APPTAINER_IMAGE="${here}/${APPTAINER_IMAGE}" ;;
    esac
    APPTAINER_NETWORK="${AGENT_APPTAINER_NETWORK:-$(env_value AGENT_APPTAINER_NETWORK)}"
    APPTAINER_NETWORK="${APPTAINER_NETWORK:-isolated}"
    APPTAINER_NV="${AGENT_APPTAINER_NV:-$(env_value AGENT_APPTAINER_NV)}"
    APPTAINER_NV="${APPTAINER_NV:-auto}"
    APPTAINER_CACHE_DIR="${AGENT_APPTAINER_CACHE_DIR:-$(env_value AGENT_APPTAINER_CACHE_DIR)}"
    APPTAINER_CACHE_DIR="${APPTAINER_CACHE_DIR:-${APPTAINER_RUNTIME_DIR}/cache}"
    APPTAINER_STORE_DIR="${AGENT_APPTAINER_STORE_DIR:-$(env_value AGENT_APPTAINER_STORE_DIR)}"
    APPTAINER_STORE_DIR="${APPTAINER_STORE_DIR:-${APPTAINER_RUNTIME_DIR}/store}"
    APPTAINER_DATA_DIR="${AGENT_APPTAINER_DATA_DIR:-$(env_value AGENT_APPTAINER_DATA_DIR)}"
    APPTAINER_REFERENCES_DIR="${AGENT_APPTAINER_REFERENCES_DIR:-$(env_value AGENT_APPTAINER_REFERENCES_DIR)}"
    APPTAINER_REFERENCES_DIR="${APPTAINER_REFERENCES_DIR:-${here}/references}"
    KEYPROXY_PORT="${KEYPROXY_PORT:-$(env_value KEYPROXY_PORT)}"
    KEYPROXY_PORT="${KEYPROXY_PORT:-4141}"
    APPTAINER_ENV_FILE="${APPTAINER_RUNTIME_DIR}/agent.env"
    APPTAINER_KEYPROXY_SOCKET="${APPTAINER_RUNTIME_DIR}/keyproxy/keyproxy.sock"
    APPTAINER_KEYPROXY_PID="${APPTAINER_RUNTIME_DIR}/keyproxy/keyproxy.pid"
    APPTAINER_KEYPROXY_LOG="${APPTAINER_RUNTIME_DIR}/keyproxy/keyproxy.log"
    APPTAINER_SOCKET="${APPTAINER_RUNTIME_DIR}/sock/0"
    export APPTAINER_INSTANCE APPTAINER_RUNTIME_DIR APPTAINER_IMAGE
    export APPTAINER_NETWORK APPTAINER_NV KEYPROXY_PORT
    export APPTAINER_CACHE_DIR APPTAINER_STORE_DIR APPTAINER_DATA_DIR
    export APPTAINER_REFERENCES_DIR
}

apptainer_require_command() {
    command -v apptainer >/dev/null 2>&1 || {
        echo "Error: apptainer is not installed or not on PATH." >&2
        return 1
    }
    command -v python3 >/dev/null 2>&1 || {
        echo "Error: python3 is required on the host for keyproxy." >&2
        return 1
    }
}

apptainer_prepare_runtime() {
    mkdir -p "${APPTAINER_RUNTIME_DIR}/sock" \
        "${APPTAINER_RUNTIME_DIR}/keyproxy" \
        "${here}/sessions/home" \
        "${APPTAINER_CACHE_DIR}" \
        "${APPTAINER_STORE_DIR}"
    chmod 700 "${APPTAINER_RUNTIME_DIR}" "${APPTAINER_RUNTIME_DIR}/keyproxy"
    case "${APPTAINER_CACHE_DIR}" in
        "${APPTAINER_RUNTIME_DIR}"/*) chmod 700 "${APPTAINER_CACHE_DIR}" ;;
    esac
    if [ ! -d "${APPTAINER_REFERENCES_DIR}" ]; then
        echo "Error: references directory not found: ${APPTAINER_REFERENCES_DIR}" >&2
        return 1
    fi
    if [ -n "${APPTAINER_DATA_DIR}" ] && [ ! -d "${APPTAINER_DATA_DIR}" ]; then
        echo "Error: data directory not found: ${APPTAINER_DATA_DIR}" >&2
        return 1
    fi
}

apptainer_keyproxy_health() {
    if [ "${APPTAINER_NETWORK}" = "isolated" ]; then
        curl --unix-socket "${APPTAINER_KEYPROXY_SOCKET}" -fsS \
            "http://localhost/health" >/dev/null 2>&1
    else
        curl -fsS "http://127.0.0.1:${KEYPROXY_PORT}/health" >/dev/null 2>&1
    fi
}

apptainer_start_keyproxy() {
    if apptainer_keyproxy_health; then
        return 0
    fi
    if [ -f "${APPTAINER_KEYPROXY_PID}" ]; then
        local old_pid
        old_pid="$(cat "${APPTAINER_KEYPROXY_PID}" 2>/dev/null || true)"
        if [ -n "${old_pid}" ] && kill -0 "${old_pid}" 2>/dev/null; then
            kill "${old_pid}" 2>/dev/null || true
        fi
    fi
    rm -f "${APPTAINER_KEYPROXY_SOCKET}" "${APPTAINER_KEYPROXY_PID}"
    if [ "${APPTAINER_NETWORK}" = "isolated" ]; then
        ENVFILE="${here}/.env" SOCKET_PATH="${APPTAINER_KEYPROXY_SOCKET}" \
            python3 -I "${here}/proxy/keyproxy.py" \
            >>"${APPTAINER_KEYPROXY_LOG}" 2>&1 &
    else
        ENVFILE="${here}/.env" BIND=127.0.0.1 PORT="${KEYPROXY_PORT}" \
            python3 -I "${here}/proxy/keyproxy.py" \
            >>"${APPTAINER_KEYPROXY_LOG}" 2>&1 &
    fi
    echo $! >"${APPTAINER_KEYPROXY_PID}"
    local _
    for _ in $(seq 1 30); do
        if apptainer_keyproxy_health; then
            return 0
        fi
        sleep 1
    done
    echo "Error: keyproxy did not become healthy. See ${APPTAINER_KEYPROXY_LOG}." >&2
    tail -20 "${APPTAINER_KEYPROXY_LOG}" >&2 || true
    return 1
}

apptainer_stop_keyproxy() {
    if [ -f "${APPTAINER_KEYPROXY_PID}" ]; then
        local pid
        pid="$(cat "${APPTAINER_KEYPROXY_PID}" 2>/dev/null || true)"
        if [ -n "${pid}" ]; then
            kill "${pid}" 2>/dev/null || true
        fi
        rm -f "${APPTAINER_KEYPROXY_PID}"
    fi
    rm -f "${APPTAINER_KEYPROXY_SOCKET}" "${APPTAINER_SOCKET}"
}

apptainer_write_env() {
    local env_file="${APPTAINER_ENV_FILE}"
    local model model_name
    model="${CLAUDE_MODEL:-$(env_value CLAUDE_MODEL)}"
    model="${model:-accounts/fireworks/models/deepseek-v4p1-flash-1017}"
    model_name="${CLAUDE_MODEL_NAME:-$(env_value CLAUDE_MODEL_NAME)}"
    model_name="${model_name:-DeepSeek V4.1 Flash}"
    : >"${env_file}"
    chmod 600 "${env_file}"
    {
        printf 'AGENT_RUNTIME=apptainer\n'
        printf 'AGENT_STARTED_BY_WRAPPER=1\n'
        printf 'AGENT_OFFLINE=1\n'
        printf 'AGENT_UI=%s\n' "${AGENT_UI}"
        printf 'AGENT_PORT=%s\n' "${AGENT_PORT}"
        printf 'AGENT_TITLE=%s\n' "${AGENT_TITLE:-$(env_value AGENT_TITLE)}"
        printf 'AGENT_JUPYTER_HIGHCONTRAST=%s\n' "${AGENT_JUPYTER_HIGHCONTRAST:-$(env_value AGENT_JUPYTER_HIGHCONTRAST)}"
        printf 'CLAUDE_CONFIG_DIR=/sessions/claude\n'
        printf 'CLAUDE_MODEL=%s\n' "${model}"
        printf 'CLAUDE_MODEL_NAME=%s\n' "${model_name}"
        printf 'ANTHROPIC_MODEL=%s\n' "${model}"
        printf 'ANTHROPIC_CUSTOM_MODEL_OPTION=%s\n' "${model}"
        printf 'ANTHROPIC_CUSTOM_MODEL_OPTION_NAME=%s\n' "${model_name}"
        printf 'ANTHROPIC_BASE_URL=http://127.0.0.1:%s\n' "${KEYPROXY_PORT}"
        printf 'ANTHROPIC_AUTH_TOKEN=local-keyproxy\n'
        printf 'KEYPROXY_PORT=%s\n' "${KEYPROXY_PORT}"
        printf 'CLAUDE_CODE_MAX_CONTEXT_TOKENS=%s\n' "${CLAUDE_CODE_MAX_CONTEXT_TOKENS:-$(env_value CLAUDE_CODE_MAX_CONTEXT_TOKENS)}"
        printf 'CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1\n'
        printf 'CLAUDE_CODE_DISABLE_ALTERNATE_SCREEN=%s\n' "${CLAUDE_CODE_DISABLE_ALTERNATE_SCREEN:-$(env_value CLAUDE_CODE_DISABLE_ALTERNATE_SCREEN)}"
        printf 'HOME=/home/agent\n'
        printf 'PATH=/opt/conda/bin:/usr/local/bin:/usr/bin:/bin\n'
        printf 'TMPDIR=/tmp\n'
        printf 'JUPYTER_RUNTIME_DIR=/tmp/jupyter-runtime\n'
        printf 'DOCKER_STACKS_JUPYTER_CMD=%s\n' "${AGENT_UI}"
        printf 'JUPYTER_PORT=%s\n' "${JUPYTER_PORT:-8888}"
        printf 'NB_USER=%s\n' "${USER:-$(id -un)}"
        printf 'NB_UID=%s\n' "$(id -u)"
        printf 'NB_GID=%s\n' "$(id -g)"
        printf 'USER=%s\n' "${USER:-$(id -un)}"
        printf 'LOGNAME=%s\n' "${LOGNAME:-${USER:-$(id -un)}}"
        printf 'LANG=%s\n' "${LANG:-C.UTF-8}"
        printf 'TERM=%s\n' "${TERM:-xterm-256color}"
        printf 'GIT_CONFIG_COUNT=1\n'
        printf 'GIT_CONFIG_KEY_0=safe.directory\n'
        printf 'GIT_CONFIG_VALUE_0=*\n'
        printf 'GIT_CEILING_DIRECTORIES=/work\n'
        printf 'GIT_AUTHOR_NAME=%s\n' "${GIT_AUTHOR_NAME:-$(env_value GIT_AUTHOR_NAME)}"
        printf 'GIT_AUTHOR_EMAIL=%s\n' "${GIT_AUTHOR_EMAIL:-$(env_value GIT_AUTHOR_EMAIL)}"
        printf 'GIT_COMMITTER_NAME=%s\n' "${GIT_COMMITTER_NAME:-$(env_value GIT_COMMITTER_NAME)}"
        printf 'GIT_COMMITTER_EMAIL=%s\n' "${GIT_COMMITTER_EMAIL:-$(env_value GIT_COMMITTER_EMAIL)}"
        if [ "${AGENT_PORT}" != "sock" ]; then
            printf 'JUPYTER_TOKEN=%s\n' "${AGENT_TOKEN}"
        fi
        if [ "${APPTAINER_NETWORK}" = "isolated" ]; then
            printf 'KEYPROXY_SOCKET=/run/keyproxy/keyproxy.sock\n'
        fi
        if [ -n "${CUDA_VISIBLE_DEVICES:-}" ]; then
            printf 'CUDA_VISIBLE_DEVICES=%s\n' "${CUDA_VISIBLE_DEVICES}"
        fi
        if [ -n "${CLAUDE_CODE_NO_FLICKER:-$(env_value CLAUDE_CODE_NO_FLICKER)}" ]; then
            printf 'CLAUDE_CODE_NO_FLICKER=%s\n' "${CLAUDE_CODE_NO_FLICKER:-$(env_value CLAUDE_CODE_NO_FLICKER)}"
        fi
        if [ -n "${CLAUDE_CODE_SCROLL_SPEED:-$(env_value CLAUDE_CODE_SCROLL_SPEED)}" ]; then
            printf 'CLAUDE_CODE_SCROLL_SPEED=%s\n' "${CLAUDE_CODE_SCROLL_SPEED:-$(env_value CLAUDE_CODE_SCROLL_SPEED)}"
        fi
        if [ -n "${CLAUDE_CODE_ALT_SCREEN_FULL_REPAINT:-$(env_value CLAUDE_CODE_ALT_SCREEN_FULL_REPAINT)}" ]; then
            printf 'CLAUDE_CODE_ALT_SCREEN_FULL_REPAINT=%s\n' "${CLAUDE_CODE_ALT_SCREEN_FULL_REPAINT:-$(env_value CLAUDE_CODE_ALT_SCREEN_FULL_REPAINT)}"
        fi
    } >>"${env_file}"
}

apptainer_use_nv() {
    case "${APPTAINER_NV}" in
        1|true|yes|on) return 0 ;;
        0|false|no|off) return 1 ;;
        auto) command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi -L >/dev/null 2>&1 ;;
        *) return 1 ;;
    esac
}

apptainer_start() {
    local build=0
    if [ "${1:-}" = "--build" ]; then
        build=1
        shift
    fi
    apptainer_require_command
    apptainer_settings
    apptainer_prepare_runtime
    if [ "${APPTAINER_NETWORK}" != "isolated" ] && [ "${APPTAINER_NETWORK}" != "host" ]; then
        echo "Error: AGENT_APPTAINER_NETWORK must be 'isolated' or 'host'." >&2
        return 1
    fi
    if [ "${APPTAINER_NETWORK}" = "isolated" ] && [ "${AGENT_PORT}" != "sock" ]; then
        echo "Error: isolated Apptainer networking requires AGENT_PORT=sock." >&2
        return 1
    fi
    if [ "${APPTAINER_NETWORK}" = "host" ]; then
        echo "Warning: AGENT_APPTAINER_NETWORK=host weakens network isolation." >&2
    fi
    if [ "${build}" = "1" ]; then
        "${here}/apptainer/build.sh"
    fi
    if [ ! -f "${APPTAINER_IMAGE}" ]; then
        echo "Error: SIF not found: ${APPTAINER_IMAGE}" >&2
        echo "Build it first with: apptainer/build.sh" >&2
        return 1
    fi
    apptainer_start_keyproxy || return 1
    apptainer_write_env

    local args=(instance start --containall --cleanenv \
        --no-mount home,cwd,hostfs \
        --workdir /work \
        --env-file "${APPTAINER_ENV_FILE}" \
        --pid-file "${APPTAINER_RUNTIME_DIR}/agent.pid" \
        --bind "${here}/work:/work" \
        --bind "${APPTAINER_CACHE_DIR}:/cache" \
        --bind "${APPTAINER_STORE_DIR}:/store" \
        --bind "${APPTAINER_REFERENCES_DIR}:/references:ro" \
        --bind "${here}/sessions:/sessions" \
        --bind "${here}/sessions/home:/home/agent" \
        --bind "${APPTAINER_RUNTIME_DIR}/sock:/sock" \
        --bind "${APPTAINER_RUNTIME_DIR}/keyproxy:/run/keyproxy" \
        --bind "${here}/CLAUDE.md:/agent/CLAUDE.md:ro" \
        --bind "${here}/skills:/agent/skills:ro" \
        --bind "${here}/jupyter/managed-settings.json:/etc/claude-code/managed-settings.json:ro" \
        --bind "${here}/.git/modules:/.git/modules:ro")
    if [ -n "${APPTAINER_DATA_DIR}" ]; then
        args+=(--bind "${APPTAINER_DATA_DIR}:/data:ro")
    fi
    if apptainer instance start --help 2>&1 | grep -q -- '--no-privs'; then
        args+=(--no-privs)
    fi
    if [ "${APPTAINER_NETWORK}" = "isolated" ]; then
        args+=(--net --network none)
    fi
    if apptainer_use_nv; then
        args+=(--nv)
    fi
    args+=("${APPTAINER_IMAGE}" "${APPTAINER_INSTANCE}")
    if ! apptainer "${args[@]}"; then
        apptainer_stop_keyproxy
        return 1
    fi

    local code="" _
    for _ in $(seq 1 60); do
        if [ "${AGENT_PORT}" = "sock" ]; then
            code="$(curl --unix-socket "${APPTAINER_SOCKET}" -s -o /dev/null -w '%{http_code}' "http://localhost${AGENT_UI_PATH}" 2>/dev/null || true)"
        else
            code="$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${AGENT_PORT}${AGENT_UI_PATH}" 2>/dev/null || true)"
        fi
        if [ -n "${code}" ] && [ "${code}" != "000" ]; then
            break
        fi
        sleep 1
    done
    if [ -z "${code:-}" ] || [ "${code}" = "000" ]; then
        echo "Warning: could not connect to the Apptainer Jupyter server." >&2
        echo "Check: apptainer instance list --logs" >&2
        echo "Keyproxy log: ${APPTAINER_KEYPROXY_LOG}" >&2
        apptainer instance stop -s SIGTERM -t 10 "${APPTAINER_INSTANCE}" >/dev/null 2>&1 || true
        apptainer_stop_keyproxy
        return 1
    fi

    if [ "${AGENT_PORT}" = "sock" ]; then
        print_socket_instructions "${APPTAINER_SOCKET}"
    else
        local url="http://127.0.0.1:${AGENT_PORT}${AGENT_UI_PATH}"
        if [ -n "${AGENT_TOKEN}" ]; then
            url="${url}?token=${AGENT_TOKEN}"
        fi
        print_tcp_details "${url}"
    fi
    print_claude_hint
}

apptainer_status() {
    apptainer_settings
    if ! apptainer_instance_list_has_instance; then
        echo "Agent not running."
        return 0
    fi
    apptainer instance list
    echo
    if apptainer_keyproxy_health; then
        echo "keyproxy: healthy"
    else
        echo "keyproxy: not healthy"
    fi
    if [ -S "${APPTAINER_SOCKET}" ]; then
        echo "socket:   ${APPTAINER_SOCKET} (present)"
    else
        echo "socket:   ${APPTAINER_SOCKET} (missing)"
    fi
    if [ "${AGENT_PORT}" = "sock" ]; then
        print_socket_instructions "${APPTAINER_SOCKET}"
    else
        local url="http://127.0.0.1:${AGENT_PORT}${AGENT_UI_PATH}"
        print_tcp_details "${url}"
    fi
    echo "Sessions:    ${here}/sessions/claude/projects/-work"
}

apptainer_instance_list_has_instance() {
    apptainer instance list 2>/dev/null | grep -q "${APPTAINER_INSTANCE}" 2>/dev/null
}

apptainer_stop() {
    apptainer_settings
    if apptainer_instance_list_has_instance; then
        apptainer instance stop -s SIGTERM -t 30 "${APPTAINER_INSTANCE}"
    fi
    apptainer_stop_keyproxy
    rm -f "${APPTAINER_RUNTIME_DIR}/agent.pid"
}

apptainer_claude() {
    apptainer_settings
    exec apptainer exec "instance://${APPTAINER_INSTANCE}" claude "$@"
}

apptainer_exec() {
    apptainer_settings
    exec apptainer exec "instance://${APPTAINER_INSTANCE}" "$@"
}
