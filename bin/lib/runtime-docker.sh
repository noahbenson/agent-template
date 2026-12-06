#!/usr/bin/env bash
# Docker Compose runtime backend.

docker_compose_files() {
    DOCKER_COMPOSE_FILES=(-f docker-compose.yml)
    if [ "${AGENT_PORT}" != "sock" ]; then
        DOCKER_COMPOSE_FILES+=(-f docker-compose.tcp.yml)
    fi
}

docker_start() {
    docker_compose_files
    local up_args=(-d)
    local image_name container_id image_id container_image_id
    image_name="$(docker compose "${DOCKER_COMPOSE_FILES[@]}" config --images 2>/dev/null | grep -E -- '-agent$' | head -n 1 || true)"
    container_id="$(docker compose "${DOCKER_COMPOSE_FILES[@]}" ps -q agent 2>/dev/null | head -n 1 || true)"
    if [ -n "${image_name}" ] && [ -n "${container_id}" ]; then
        image_id="$(docker image inspect -f '{{.Id}}' "${image_name}" 2>/dev/null || true)"
        container_image_id="$(docker inspect -f '{{.Image}}' "${container_id}" 2>/dev/null || true)"
        if [ -n "${image_id}" ] && [ -n "${container_image_id}" ] && [ "${image_id}" != "${container_image_id}" ]; then
            up_args+=(--force-recreate)
        fi
    fi
    AGENT_STARTED_BY_WRAPPER=1 docker compose "${DOCKER_COMPOSE_FILES[@]}" up "${up_args[@]}" "$@"

    if [ "${AGENT_PORT}" = "sock" ]; then
        local code=""
        local _
        for _ in $(seq 1 30); do
            code="$(curl --unix-socket "${here}/sock/0" -s -o /dev/null -w '%{http_code}' "http://localhost${AGENT_UI_PATH}" 2>/dev/null || true)"
            if [ -n "${code}" ] && [ "${code}" != "000" ]; then
                break
            fi
            sleep 1
        done
        if [ -z "${code:-}" ] || [ "${code}" = "000" ]; then
            echo "Warning: could not connect to the Unix socket; check: docker compose logs agent" >&2
        fi
        print_socket_instructions "${here}/sock/0"
    else
        local url="http://127.0.0.1:${AGENT_PORT}${AGENT_UI_PATH}"
        local code=""
        local _
        for _ in $(seq 1 30); do
            code="$(curl -s -o /dev/null -w '%{http_code}' "${url}" 2>/dev/null || true)"
            if [ -n "${code}" ] && [ "${code}" != "000" ]; then
                break
            fi
            sleep 1
        done
        if [ -n "${AGENT_TOKEN}" ]; then
            url="${url}?token=${AGENT_TOKEN}"
        fi
        print_tcp_details "${url}"
    fi
    print_claude_hint
}

docker_status() {
    docker_compose_files
    local ids
    ids="$(docker compose "${DOCKER_COMPOSE_FILES[@]}" ps -q agent)"
    if [ -z "${ids}" ]; then
        echo "Agent not running."
        return 0
    fi
    docker compose "${DOCKER_COMPOSE_FILES[@]}" ps
    echo
    if [ "${AGENT_PORT}" = "sock" ]; then
        echo "${AGENT_UI_LABEL} Unix socket:"
        echo "  ${here}/sock/0"
        if [ -S "${here}/sock/0" ]; then
            echo "  (socket present)"
        else
            echo "  (socket missing)"
        fi
        print_socket_instructions "${here}/sock/0"
    else
        local url="http://127.0.0.1:${AGENT_PORT}${AGENT_UI_PATH}"
        if [ -n "${AGENT_TOKEN}" ]; then
            url="${url}?token=${AGENT_TOKEN}"
        fi
        print_tcp_details "${url}"
    fi
    echo "Sessions:    ${here}/sessions/claude/projects/-work"
}

docker_stop() {
    docker_compose_files
    docker compose "${DOCKER_COMPOSE_FILES[@]}" down "$@"
}

docker_claude() {
    exec docker compose -f docker-compose.yml exec -it agent claude "$@"
}

docker_exec() {
    exec docker compose -f docker-compose.yml exec -it agent "$@"
}
