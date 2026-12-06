#!/usr/bin/env python3
"""A tiny, fixed-destination credential-injecting proxy.

The proxy holds one API key in memory and forwards allowed requests to a
single fixed upstream. It is deliberately not a general-purpose proxy:

* only ``/v1`` and ``/v1/...`` paths are forwarded;
* the upstream host is fixed by ``ANTHROPIC_UPSTREAM``;
* client ``Authorization`` / ``X-Api-Key`` headers are discarded and replaced
  with the real bearer token;
* no request or response bodies are logged.

The key is read once from ``/root/envfile`` (a standard dotenv-style file) and
never written anywhere else.
"""

from __future__ import annotations

import http.client
import os
import socket
import ssl
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

ENVFILE = os.environ.get("ENVFILE", "/root/envfile")
UPSTREAM = os.environ.get(
    "ANTHROPIC_UPSTREAM", "https://api.fireworks.ai/inference"
)
BIND = os.environ.get("BIND", "0.0.0.0")
PORT = int(os.environ.get("PORT", "4141"))
SOCKET_PATH = os.environ.get("SOCKET_PATH", "").strip()
UPSTREAM_TIMEOUT = float(os.environ.get("UPSTREAM_TIMEOUT", "1800"))
MAX_BODY = int(os.environ.get("MAX_BODY", str(64 * 1024 * 1024)))

HOP_BY_HOP = {
    "connection",
    "keep-alive",
    "proxy-authenticate",
    "proxy-authorization",
    "te",
    "trailer",
    "trailers",
    "transfer-encoding",
    "upgrade",
}

# Headers not forwarded from the client; these are discarded or replaced.
CLIENT_SKIP = HOP_BY_HOP | {
    "host",
    "authorization",
    "x-api-key",
    "content-length",
    "accept-encoding",
}

# Headers not copied from the upstream response. Server/Date are added by
# BaseHTTPRequestHandler; skipping the upstream copies avoids duplicates.
RESPONSE_SKIP = HOP_BY_HOP | {
    "content-length",
    "transfer-encoding",
    "connection",
    "server",
    "date",
}


def parse_env_file(path: str) -> dict[str, str]:
    """Parse a dotenv-style file without executing it."""
    values: dict[str, str] = {}
    try:
        with open(path, "r", encoding="utf-8") as fh:
            for raw in fh:
                line = raw.strip()
                if not line or line.startswith("#"):
                    continue
                if line.startswith("export "):
                    line = line[7:].lstrip()
                if "=" not in line:
                    continue
                key, value = line.split("=", 1)
                key = key.strip()
                value = value.strip()
                if len(value) >= 2 and value[0] == value[-1] and value[0] in "\"'":
                    value = value[1:-1]
                if key:
                    values[key] = value
    except FileNotFoundError as exc:
        raise RuntimeError(f"credential file not found: {path}") from exc
    return values


def load_key(path: str) -> str:
    values = parse_env_file(path)
    key = values.get("ANTHROPIC_API_KEY") or values.get("FIREWORKS_API_KEY")
    if not key:
        raise RuntimeError(
            f"{path} does not define ANTHROPIC_API_KEY (or FIREWORKS_API_KEY)"
        )
    return key


def parse_upstream(url: str):
    parsed = urlsplit(url)
    if parsed.scheme not in ("http", "https") or not parsed.hostname:
        raise RuntimeError(f"invalid ANTHROPIC_UPSTREAM: {url!r}")
    return parsed


UP = parse_upstream(UPSTREAM)
UP_BASE_PATH = UP.path.rstrip("/")
API_KEY = load_key(ENVFILE)


class UnixThreadingHTTPServer(ThreadingHTTPServer):
    address_family = socket.AF_UNIX


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    # ----- logging -----------------------------------------------------

    def log_request(self, code="-", size="-") -> None:
        # Health checks run frequently; keep them out of the log.
        if urlsplit(self.path).path == "/health":
            return
        super().log_request(code, size)

    def log_message(self, fmt: str, *args) -> None:
        # BaseHTTPRequestHandler logs the request line here. Do not log
        # headers or bodies, which may contain credentials or private data.
        sys.stderr.write("%s - %s\n" % (self.address_string(), fmt % args))
        sys.stderr.flush()

    # ----- methods -----------------------------------------------------

    def do_GET(self) -> None:  # noqa: N802
        self._serve()

    def do_POST(self) -> None:  # noqa: N802
        self._serve()

    def do_PUT(self) -> None:  # noqa: N802
        self._serve()

    def do_PATCH(self) -> None:  # noqa: N802
        self._serve()

    def do_DELETE(self) -> None:  # noqa: N802
        self._serve()

    def do_HEAD(self) -> None:  # noqa: N802
        self._serve()

    # ----- implementation ---------------------------------------------

    def _send_plain(self, status: int, body: bytes, content_type: str = "text/plain") -> None:
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Connection", "close")
        self.close_connection = True
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)
            self.wfile.flush()

    def _read_body(self) -> bytes | None:
        encoding = self.headers.get("Transfer-Encoding", "").lower()
        if "chunked" in encoding:
            chunks: list[bytes] = []
            total = 0
            while True:
                line = self.rfile.readline(65536)
                if not line:
                    break
                try:
                    size = int(line.strip().split(b";")[0], 16)
                except ValueError:
                    self._send_plain(400, b"invalid chunked body\n")
                    return None
                if size == 0:
                    while True:
                        trailer = self.rfile.readline(65536)
                        if trailer in (b"\r\n", b"\n", b""):
                            break
                    break
                total += size
                if total > MAX_BODY:
                    self._send_plain(413, b"request body too large\n")
                    return None
                chunks.append(self.rfile.read(size))
                self.rfile.read(2)  # trailing CRLF
            return b"".join(chunks)

        length = self.headers.get("Content-Length")
        if length is None:
            return b""
        try:
            size = int(length)
        except ValueError:
            self._send_plain(400, b"invalid Content-Length\n")
            return None
        if size < 0 or size > MAX_BODY:
            self._send_plain(413, b"request body too large\n")
            return None
        return self.rfile.read(size) if size else b""

    def _serve(self) -> None:
        request_path = urlsplit(self.path).path
        if request_path == "/health":
            self._send_plain(200, b"ok\n")
            return
        if not (request_path == "/v1" or request_path.startswith("/v1/")):
            self._send_plain(404, b"not found\n")
            return

        body = self._read_body()
        if body is None:
            return

        headers: dict[str, str] = {}
        for key, value in self.headers.items():
            if key.lower() in CLIENT_SKIP:
                continue
            headers[key] = value
        headers["Host"] = UP.netloc
        headers["Authorization"] = f"Bearer {API_KEY}"
        headers["Accept-Encoding"] = "identity"
        if body:
            headers["Content-Length"] = str(len(body))

        target = UP_BASE_PATH + self.path
        conn = None
        response = None
        try:
            if UP.scheme == "https":
                conn = http.client.HTTPSConnection(
                    UP.hostname,
                    UP.port or 443,
                    timeout=UPSTREAM_TIMEOUT,
                    context=ssl.create_default_context(),
                )
            else:
                conn = http.client.HTTPConnection(
                    UP.hostname,
                    UP.port or 80,
                    timeout=UPSTREAM_TIMEOUT,
                )
            conn.request(
                self.command,
                target,
                body=body if body else None,
                headers=headers,
            )
            response = conn.getresponse()
        except Exception as exc:  # noqa: BLE001 - report upstream failures
            self._send_plain(502, f"upstream error: {exc}\n".encode("utf-8"))
            if conn is not None:
                conn.close()
            return

        try:
            self.send_response(response.status, response.reason)
            for key, value in response.getheaders():
                if key.lower() in RESPONSE_SKIP:
                    continue
                self.send_header(key, value)

            no_body = (
                self.command == "HEAD"
                or response.status in (204, 304)
                or 100 <= response.status < 200
            )
            if no_body:
                self.send_header("Content-Length", "0")
                self.end_headers()
            else:
                self.send_header("Transfer-Encoding", "chunked")
                self.send_header("Connection", "close")
                self.close_connection = True
                self.end_headers()
                while True:
                    chunk = response.read1(8192)
                    if not chunk:
                        break
                    self.wfile.write(f"{len(chunk):X}\r\n".encode("ascii"))
                    self.wfile.write(chunk)
                    self.wfile.write(b"\r\n")
                    self.wfile.flush()
                self.wfile.write(b"0\r\n\r\n")
                self.wfile.flush()
        except (BrokenPipeError, ConnectionResetError):
            pass
        finally:
            if response is not None:
                response.close()
            if conn is not None:
                conn.close()


def main() -> int:
    socket_file: Path | None = None
    if SOCKET_PATH:
        socket_file = Path(SOCKET_PATH)
        socket_file.parent.mkdir(parents=True, exist_ok=True)
        try:
            socket_file.unlink()
        except FileNotFoundError:
            pass
        server = UnixThreadingHTTPServer(str(socket_file), Handler)
        os.chmod(socket_file, 0o600)
        target = str(socket_file)
    else:
        server = ThreadingHTTPServer((BIND, PORT), Handler)
        target = f"{BIND}:{PORT}"
    server.daemon_threads = True
    print(f"keyproxy: listening on {target}; upstream={UPSTREAM}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
        if socket_file is not None:
            try:
                socket_file.unlink()
            except FileNotFoundError:
                pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
