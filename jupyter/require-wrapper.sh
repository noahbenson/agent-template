#!/bin/sh
# Compose cannot choose TCP vs Unix-socket mode from AGENT_PORT. This guard
# succeeds only when bin/agent-start supplied the marker.
if [ "${AGENT_STARTED_BY_WRAPPER:-}" = "1" ]; then
    exit 0
fi

echo "ERROR: Start this project with bin/agent-start." >&2
echo "Plain docker compose cannot choose TCP vs Unix-socket mode from AGENT_PORT." >&2
exit 1
