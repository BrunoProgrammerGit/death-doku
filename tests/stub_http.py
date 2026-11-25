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
import socket
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any
from urllib.parse import parse_qs, urlparse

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
    "admin": {
        "userId": "stub-admin",
        "username": "admin",
        "email": "admin@example.test",
        "name": "Admin",
        "avatar": DEFAULT_AVATAR,
        "language": "es",
        "tutorialCompleted": False,
        "experience": 0,
        "streak": 0,
        "roles": ["USER", "ADMIN"],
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
    "case_list_data": [
        {"id": "seed-home-1", "title": "Muerte en la cocina", "category": "HOGAR", "difficulty": "EASY", "rows": 3, "columns": 3},
        {"id": "seed-office-1", "title": "Fraude en la oficina", "category": "OFICINAS", "difficulty": "MEDIUM", "rows": 3, "columns": 3},
        {"id": "seed-work-1", "title": "Accidente en la obra", "category": "TRABAJO", "difficulty": "HARD", "rows": 3, "columns": 3},
        {"id": "seed-tourist-1", "title": "Misterio en el museo", "category": "TURISTICO", "difficulty": "MEDIUM", "rows": 3, "columns": 3},
    ],
    "case_list_responses": [],
    "case_detail_response": None,
    "case_hint_response": None,
    "admin_case_create_response": {"id": "admin-case-1", "title": "Caso nuevo", "category": "MISTERIO", "difficulty": "EASY", "rows": 1, "columns": 1},
    "classic_attempt_response": {"valid": False, "status": "IN_PROGRESS"},
    "timed_create_response": {"matchId": "timed-match-stub", "caseId": "seed-home-1", "status": "IN_PROGRESS", "startedAt": 100, "deadline": 200},
    "timed_finish_response": {"won": True, "timeSeconds": 45, "bonus": 10, "xpDelta": 20},
    "versus_create_response": {"matchId": "versus-match-stub", "caseId": None, "status": "WAITING"},
    "versus_cancel_response": {"matchId": "versus-match-stub", "status": "CANCELLED"},
    "versus_open_response": [],
    "versus_join_response": {"matchId": "versus-match-stub", "caseId": "seed-home-1", "status": "IN_PROGRESS"},
    "versus_progress_response": {"caseId": "seed-home-1", "me": 0.5, "rival": 0.25},
    "versus_submit_response": {"winnerId": "stub-user", "matchId": "versus-match-stub", "xpDelta": 20},
    "match_saga_response": {"matchId": "timed-match-stub", "status": "PENDING", "correlationId": "stub-correlation", "results": []},
    "match_http_status": 200,
    "match_http_status_sequence": [],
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
        parsed = urlparse(self.path)
        with STATE_LOCK:
            STATE["requests"].append(
                {
                    "method": self.command,
                    "path": parsed.path,
                    "query": parse_qs(parsed.query),
                    "body": body,
                }
            )
            STATE["requests"] = STATE["requests"][-50:]

    def _take_case_response(self, key: str, default_data: Any) -> dict[str, Any]:
        with STATE_LOCK:
            if key == "case_list_responses":
                responses = STATE.get(key, [])
                if responses:
                    response = responses.pop(0)
                    if isinstance(response, dict):
                        result = dict(response)
                        result.setdefault("data", default_data)
                        return result
                    return {"data": default_data}
                default_data = STATE.get("case_list_data", default_data)
            else:
                response = STATE.get(key)
                if isinstance(response, dict):
                    result = dict(response)
                    result.setdefault("data", default_data)
                    return result
        return {"data": json.loads(json.dumps(default_data))}

    def _send_case_response(self, response: dict[str, Any]) -> None:
        delay_ms = max(0, min(5000, int(response.get("delay_ms", 0))))
        if delay_ms:
            time.sleep(delay_ms / 1000.0)
        if bool(response.get("disconnect", False)):
            self.close_connection = True
            try:
                self.connection.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass
            self.connection.close()
            return
        status = int(response.get("status", 200))
        payload = response.get("data")
        if status < 200 or status >= 300:
            if payload is None:
                payload = {"message": "Respuesta de prueba controlada"}
        self._send(status, payload)

    def _take_match_status(self) -> int:
        with STATE_LOCK:
            statuses = STATE.get("match_http_status_sequence", [])
            if statuses:
                return int(statuses.pop(0))
            return int(STATE.get("match_http_status", 200))

    def _default_case_detail(self, case_id: str) -> dict[str, Any]:
        rows, columns = 6, 8
        return {
            "id": case_id,
            "title": "Caso rectangular de prueba",
            "category": "HOGAR",
            "difficulty": "EASY",
            "rows": rows,
            "columns": columns,
            "cells": [
                {"x": x, "y": y, "occupable": True, "type": "ROOM"}
                for y in range(rows) for x in range(columns)
            ],
            "characters": [
                {"id": "victim-1", "name": "Victima de prueba", "role": "VICTIM"},
                {"id": "suspect-1", "name": "Sospechoso de prueba", "role": "SUSPECT"},
            ],
            "clues": [{"id": "clue-1", "text": "Pista de prueba"}],
            # Deliberately hostile test payload: the client must never surface these fields.
            "solution": {"killerId": "private-killer", "positions": []},
            "killerId": "private-killer",
            "is_tutorial_mode": True,
            "localTutorial": True,
            "offlineDemo": True,
        }

    # --- routes --------------------------------------------------------------
    def do_GET(self) -> None:
        parsed = urlparse(self.path)
        path = parsed.path
        case_path = path.removeprefix("/casos") if path.startswith("/casos/") else path
        if path == "/__state":
            self._send(200, _state_snapshot())
            return
        if path == "/usuarios/users/me/stats":
            self._record()
            self._send(200, {"level": 1, "xp": 0, "completedCases": 0})
            return
        if path == "/usuarios/users/me":
            self._record()
            self._send(200, _profile())
            return
        if case_path == "/cases":
            self._record()
            self._send_case_response(self._take_case_response("case_list_responses", []))
            return
        if case_path.startswith("/cases/") and case_path.endswith("/hints"):
            self._record()
            self._send_case_response(
                self._take_case_response("case_hint_response", {"level": 1, "text": "Ayuda de prueba"})
            )
            return
        if case_path.startswith("/cases/"):
            self._record()
            case_id = case_path.removeprefix("/cases/")
            self._send_case_response(
                self._take_case_response("case_detail_response", self._default_case_detail(case_id))
            )
            return
        if path == "/partidas/matches/versus/open":
            self._record()
            state = _state_snapshot()
            self._send(self._take_match_status(), state["versus_open_response"])
            return
        if path.startswith("/partidas/matches/versus/") and path.endswith("/progress"):
            self._record()
            state = _state_snapshot()
            self._send(self._take_match_status(), state["versus_progress_response"])
            return
        if path.startswith("/partidas/matches/") and path.endswith("/saga"):
            self._record()
            state = _state_snapshot()
            response = dict(state["match_saga_response"])
            response["matchId"] = path.removeprefix("/partidas/matches/").removesuffix("/saga")
            self._send(self._take_match_status(), response)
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
                for key in (
                    "profile_fixture", "put_status", "logout_status", "case_list_data",
                    "case_list_responses", "case_detail_response", "case_hint_response",
                    "admin_case_create_response",
                    "classic_attempt_response",
                    "timed_create_response", "timed_finish_response", "versus_create_response",
                    "versus_cancel_response",
                    "versus_open_response", "versus_join_response", "versus_progress_response",
                    "versus_submit_response", "match_http_status", "match_http_status_sequence",
                    "match_saga_response",
                ):
                    if key in _record_control:
                        STATE[key] = _record_control[key]
            self._send(200, _state_snapshot())
            return
        if path.endswith("/auth/device"):
            self._record()
            host, port = self.server.server_address
            if host == "0.0.0.0":
                host = "127.0.0.1"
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
        if path == "/casos/admin/cases":
            self._record(self._read_json())
            self._send(201, _state_snapshot()["admin_case_create_response"])
            return
        if path == "/partidas/matches/classic":
            self._record(self._read_json())
            self._send(200, {
                "matchId": "classic-match-stub",
                "caseId": "seed-home-1",
                "status": "IN_PROGRESS",
            })
            return
        if path == "/partidas/matches/classic/classic-match-stub/attempts":
            body = self._read_json()
            self._record(body)
            with STATE_LOCK:
                response = dict(STATE.get("classic_attempt_response", {}))
            self._send(200, response)
            return
        match_routes = {
            "/partidas/matches/timed": ("timed_create_response", "POST"),
            "/partidas/matches/versus": ("versus_create_response", "POST"),
        }
        if path in match_routes:
            self._record(self._read_json())
            key, _ = match_routes[path]
            state = _state_snapshot()
            self._send(self._take_match_status(), state.get(key))
            return
        if path.startswith("/partidas/matches/timed/") and path.endswith("/finish"):
            self._record(self._read_json())
            state = _state_snapshot()
            self._send(self._take_match_status(), state["timed_finish_response"])
            return
        if path.startswith("/partidas/matches/versus/") and path.endswith("/join"):
            self._record()
            state = _state_snapshot()
            self._send(self._take_match_status(), state["versus_join_response"])
            return
        if path.startswith("/partidas/matches/versus/") and path.endswith("/submit"):
            self._record(self._read_json())
            state = _state_snapshot()
            self._send(self._take_match_status(), state["versus_submit_response"])
            return
        self._record()
        self._send(404, {"error": "not_found"})

    def do_DELETE(self) -> None:
        path = urlparse(self.path).path
        prefix = "/partidas/matches/versus/"
        if path.startswith(prefix) and "/" not in path[len(prefix):]:
            self._record()
            state = _state_snapshot()
            self._send(self._take_match_status(), state["versus_cancel_response"])
            return
        self._record()
        self._send(404, {"error": "not_found"})

    def do_PUT(self) -> None:
        path = urlparse(self.path).path
        if path.startswith("/partidas/matches/versus/") and path.endswith("/progress"):
            body = self._read_json()
            self._record(body)
            state = _state_snapshot()
            self._send(self._take_match_status(), {"ok": True})
            return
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
