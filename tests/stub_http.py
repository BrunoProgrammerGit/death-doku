#!/usr/bin/env python3
"""Local HTTP stub for the DeathDoku Godot test suite.

It speaks just enough of the Keycloak device flow, logout and the users
profile contract for the headless UI tests. It holds no real credentials and
always answers with deliberately fake values.

Run it directly (the runner starts it automatically):

    python tests/stub_http.py --port 18180

Control endpoints used by the tests:

    POST /__reset              restore the default state
    GET  /__state              inspect the last request/body/status
    POST /__control            merge a JSON object into the state

The stub binds 127.0.0.1 only.
"""

from __future__ import annotations

import argparse
import json
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any
from urllib.parse import urlparse

DEFAULT_AVATAR = "res://assets/characters/default_character.svg"

PROFILE_FIXTURES: dict[str, dict[str, Any]] = {
    "both": {
        "userId": "stub-user",
        "username": "ana",
        "email": "ana@example.test",
        "name": "Ana",
        "avatar": DEFAULT_AVATAR,
        "language": "es",
        "tutorialCompleted": False,
        "experience": 12,
        "streak": 2,
        "roles": ["USER"],
    },
    "no_name": {
        "userId": "stub-user",
        "username": "ana",
        "email": "ana@example.test",
        "name": None,
        "avatar": DEFAULT_AVATAR,
        "language": "es",
        "tutorialCompleted": False,
        "experience": 12,
        "streak": 2,
        "roles": ["USER"],
    },
    "no_avatar": {
        "userId": "stub-user",
        "username": "ana",
        "email": "ana@example.test",
        "name": "Ana",
        "avatar": None,
        "language": "es",
        "tutorialCompleted": False,
        "experience": 12,
        "streak": 2,
        "roles": ["USER"],
    },
    "nulls": {
        "userId": "stub-user",
        "username": None,
        "email": None,
        "name": None,
        "avatar": None,
        "language": None,
        "tutorialCompleted": None,
        "experience": None,
        "streak": None,
        "roles": None,
    },
    "empty": {},
}

DEFAULT_STATE: dict[str, Any] = {
    "profile_fixture": "both",
    "put_status": 200,
    "logout_status": 204,
    "requests": [],
    "last_put": None,
    "logout_requests": 0,
    "last_logout_status": None,
}

STATE: dict[str, Any] = json.loads(json.dumps(DEFAULT_STATE))
STATE_LOCK = threading.Lock()


def _reset_state() -> None:
    with STATE_LOCK:
        STATE.clear()
        STATE.update(json.loads(json.dumps(DEFAULT_STATE)))


def _state_snapshot() -> dict[str, Any]:
    with STATE_LOCK:
        return json.loads(json.dumps(STATE))


def _profile() -> dict[str, Any]:
    with STATE_LOCK:
        fixture = STATE.get("profile_fixture", "both")
    return json.loads(json.dumps(PROFILE_FIXTURES.get(fixture, PROFILE_FIXTURES["both"])))


class StubHandler(BaseHTTPRequestHandler):
    server_version = "DeathDokuTestStub/1.0"

    def log_message(self, *args: Any) -> None:  # keep the runner output readable
        pass

    # --- helpers -------------------------------------------------------------
    def _send(self, status: int, payload: Any = None) -> None:
        body = b""
        if payload is not None:
            body = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        if body:
            self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if body:
            self.wfile.write(body)

    def _read_json(self) -> dict[str, Any]:
        length = int(self.headers.get("Content-Length", "0") or 0)
        raw = self.rfile.read(length) if length else b""
        if not raw:
            return {}
        try:
            parsed = json.loads(raw.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            return {}
        return parsed if isinstance(parsed, dict) else {}

    def _record(self, body: Any = None) -> None:
        with STATE_LOCK:
            STATE["requests"].append(
                {
                    "method": self.command,
                    "path": urlparse(self.path).path,
                    "body": body,
                }
            )
            STATE["requests"] = STATE["requests"][-50:]

    # --- routes --------------------------------------------------------------
    def do_GET(self) -> None:
        path = urlparse(self.path).path
        if path == "/__state":
            self._send(200, _state_snapshot())
            return
        if path == "/usuarios/users/me":
            self._record()
            self._send(200, _profile())
            return
        if path == "/verify":
            self._send(200, {"ok": True})
            return
        self._record()
        self._send(404, {"error": "not_found"})

    def do_POST(self) -> None:
        path = urlparse(self.path).path
        if path == "/__reset":
            _reset_state()
            self._record()
            self._send(200, {"ok": True})
            return
        if path == "/__control":
            body = self._read_json()
            _record_control = dict(body)
            with STATE_LOCK:
                for key in ("profile_fixture", "put_status", "logout_status"):
                    if key in _record_control:
                        STATE[key] = _record_control[key]
            self._send(200, _state_snapshot())
            return
        if path.endswith("/auth/device"):
            self._record()
            host, port = self.server.server_address
            base = f"http://{host}:{port}"
            self._send(
                200,
                {
                    "device_code": "stub-device-code",
                    "user_code": "ABCD-1234",
                    "verification_uri": base + "/verify",
                    "verification_uri_complete": base + "/verify?code=ABCD-1234",
                    "expires_in": 600,
                    "interval": 5,
                },
            )
            return
        if path.endswith("/token"):
            self._record()
            self._send(
                200,
                {
                    "access_token": "stub-access-token",
                    "refresh_token": "stub-refresh-token",
                    "token_type": "Bearer",
                    "expires_in": 300,
                },
            )
            return
        if path.endswith("/logout"):
            self._record()
            with STATE_LOCK:
                STATE["logout_requests"] += 1
                status = int(STATE.get("logout_status", 204))
                STATE["last_logout_status"] = status
            if status == 204:
                self._send(204)
            elif status == 400:
                self._send(400, {"error": "invalid_grant"})
            else:
                self._send(status, {"error": "stub_error"})
            return
        self._record()
        self._send(404, {"error": "not_found"})

    def do_PUT(self) -> None:
        path = urlparse(self.path).path
        if path != "/usuarios/users/me":
            self._record()
            self._send(404, {"error": "not_found"})
            return
        body = self._read_json()
        with STATE_LOCK:
            STATE["last_put"] = body
            status = int(STATE.get("put_status", 200))
        self._record(body)
        if status != 200:
            self._send(status, {"error": "stub_profile_error", "message": "STUB_PROFILE_ERROR"})
            return
        profile = _profile()
        if isinstance(body.get("name"), str):
            profile["name"] = body["name"]
        if isinstance(body.get("avatar"), str):
            profile["avatar"] = body["avatar"]
        self._send(200, profile)


def main() -> None:
    parser = argparse.ArgumentParser(description="DeathDoku local HTTP stub")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=18180)
    args = parser.parse_args()
    server = ThreadingHTTPServer((args.host, args.port), StubHandler)
    print(f"STUB_READY http://{args.host}:{args.port}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
