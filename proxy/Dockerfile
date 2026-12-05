FROM python:3.13-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

COPY keyproxy.py /usr/local/bin/keyproxy.py

# Runs as root only so it can read /root/envfile. The container is private:
# no published ports, no Docker socket, capabilities dropped, read-only root.
ENTRYPOINT ["python", "-I", "/usr/local/bin/keyproxy.py"]
