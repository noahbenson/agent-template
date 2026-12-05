FROM python:3.13-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

COPY keyproxy.py /usr/local/bin/keyproxy.py

# Runs as root with only DAC_READ_SEARCH, so it can read /root/envfile even
# when the bind-mounted file keeps its host UID and 600 permissions. The
# container is private: no published ports, no Docker socket, read-only root.
ENTRYPOINT ["python", "-I", "/usr/local/bin/keyproxy.py"]
