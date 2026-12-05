#!/usr/bin/env bash
# The public `claude` command. It points Claude Code at the local key proxy and
# the persistent session directory. It contains no credentials: the proxy is
# the only component that holds the Fireworks key.
set -euo pipefail

export CLAUDE_CONFIG_DIR="${CLAUDE_CONFIG_DIR:-/sessions/claude}"
export ANTHROPIC_BASE_URL="${ANTHROPIC_BASE_URL:-http://keyproxy:${KEYPROXY_PORT:-4141}}"
export ANTHROPIC_AUTH_TOKEN="${ANTHROPIC_AUTH_TOKEN:-local-keyproxy}"
export CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC="${CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC:-1}"
export CLAUDE_CODE_MAX_CONTEXT_TOKENS="${CLAUDE_CODE_MAX_CONTEXT_TOKENS:-200000}"
export CLAUDE_CODE_DISABLE_ALTERNATE_SCREEN="${CLAUDE_CODE_DISABLE_ALTERNATE_SCREEN:-1}"

# Git identity fallback for processes started through this wrapper.
export GIT_AUTHOR_NAME="${GIT_AUTHOR_NAME:-Agent}"
export GIT_AUTHOR_EMAIL="${GIT_AUTHOR_EMAIL:-agent@localhost}"
export GIT_COMMITTER_NAME="${GIT_COMMITTER_NAME:-$GIT_AUTHOR_NAME}"
export GIT_COMMITTER_EMAIL="${GIT_COMMITTER_EMAIL:-$GIT_AUTHOR_EMAIL}"

# Never let an inherited real key leak into this process.
unset ANTHROPIC_API_KEY

args=()
if [ -n "${CLAUDE_MODEL:-}" ]; then
    args+=(--model "${CLAUDE_MODEL}")
fi

exec /usr/local/bin/claude-real "${args[@]}" "$@"
