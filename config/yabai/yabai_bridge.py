#!/usr/bin/env python3
"""Portable loopback HTTP bridge and snapshot writer for Metrix.Bar <-> yabai."""

import json
import os
import shutil
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HOST = "127.0.0.1"
PORT = int(os.environ.get("YABAI_BRIDGE_PORT", "17429"))
SEARCH_PATH = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
YABAI = shutil.which("yabai", path=SEARCH_PATH) or "/opt/homebrew/bin/yabai"
SKHD = shutil.which("skhd", path=SEARCH_PATH) or "/opt/homebrew/bin/skhd"
STATE_DIR = Path.home() / ".local" / "state" / "metrix-bar" / "yabai"
SNAPSHOT_PATH = STATE_DIR / "snapshot.json"
WRITE_LOCK = threading.Lock()


def run_cmd(args, timeout=2.5):
    try:
        proc = subprocess.run(
            args,
            capture_output=True,
            text=True,
            timeout=timeout,
            check=False,
        )
        return proc.returncode, proc.stdout.strip(), proc.stderr.strip()
    except Exception as exc:
        return 1, "", str(exc)


def collect_state():
    rc_s, out_s, err_s = run_cmd([YABAI, "-m", "query", "--spaces"])
    if rc_s != 0 or not out_s:
        payload = {
            "ok": False,
            "error": err_s or "yabai 未运行或无响应",
            "updatedAt": int(time.time() * 1000),
            "spaces": [],
            "focusedSpace": None,
            "focusedWindow": None,
            "bridge": True,
        }
        write_snapshot(payload)
        return payload

    rc_w, out_w, _ = run_cmd([YABAI, "-m", "query", "--windows"])
    try:
        raw_spaces = json.loads(out_s)
    except Exception:
        raw_spaces = []
    try:
        raw_windows = json.loads(out_w) if rc_w == 0 and out_w else []
    except Exception:
        raw_windows = []

    windows_by_space = {}
    focused_win = None

    for w in raw_windows:
        if w.get("is-minimized") or w.get("is-hidden"):
            continue
        sp = w.get("space")
        is_sticky = bool(w.get("is-sticky", False))
        is_floating = bool(w.get("is-floating", False))
        title = (w.get("title") or "").strip()
        app = (w.get("app") or "").strip()

        if w.get("has-focus"):
            focused_win = {
                "id": w.get("id"),
                "app": app,
                "title": title,
                "space": sp,
                "isFloating": is_floating,
                "hasFullscreenZoom": bool(w.get("has-fullscreen-zoom", False)),
                "isSticky": is_sticky,
                "stackIndex": int(w.get("stack-index") or 0),
            }

        if is_sticky:
            continue
        if is_floating and not title:
            continue
        if app in ("RemoteMic", "无线麦", "网易叭哥说", "Barbee"):
            continue

        item = {
            "id": w.get("id"),
            "app": app,
            "title": title,
            "hasFocus": bool(w.get("has-focus", False)),
            "isFloating": is_floating,
            "hasFullscreenZoom": bool(w.get("has-fullscreen-zoom", False)),
            "stackIndex": int(w.get("stack-index") or 0),
        }
        windows_by_space.setdefault(sp, []).append(item)

    spaces = []
    focused_space = None
    for s in raw_spaces:
        idx = s.get("index")
        sp_wins = windows_by_space.get(idx, [])
        stack_total = sum(1 for w in sp_wins if w["stackIndex"] > 0)
        entry = {
            "index": idx,
            "id": s.get("id"),
            "display": s.get("display", 1),
            "type": s.get("type", "bsp"),
            "hasFocus": bool(s.get("has-focus", False)),
            "isVisible": bool(s.get("is-visible", False)),
            "isNativeFullscreen": bool(s.get("is-native-fullscreen", False)),
            "windowCount": len(sp_wins),
            "stackTotal": stack_total,
            "windows": sp_wins[:16],
        }
        spaces.append(entry)
        if entry["hasFocus"]:
            focused_space = entry

    if focused_win and focused_space:
        focused_win["stackTotal"] = focused_space.get("stackTotal", 0)

    payload = {
        "ok": True,
        "error": "",
        "updatedAt": int(time.time() * 1000),
        "spaces": spaces,
        "focusedSpace": focused_space,
        "focusedWindow": focused_win,
        "bridge": True,
    }
    write_snapshot(payload)
    return payload


def write_snapshot(payload):
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    tmp = STATE_DIR / f".snapshot.{os.getpid()}.{threading.get_ident()}.tmp"
    data = json.dumps(payload, ensure_ascii=False)
    with WRITE_LOCK:
        tmp.write_text(data, encoding="utf-8")
        os.replace(tmp, SNAPSHOT_PATH)


def execute_action(body):
    action = body.get("action")

    if action == "focus_space":
        idx = body.get("index")
        if not isinstance(idx, int) or idx < 1 or idx > 9:
            return False, "invalid space index"
        if idx <= 6:
            run_cmd([SKHD, "-k", f"ctrl - {idx}"])
            time.sleep(0.22)
        else:
            run_cmd([YABAI, "-m", "space", "--focus", str(idx)])
            time.sleep(0.1)
        return True, ""

    if action == "set_layout":
        layout = body.get("layout")
        if layout not in ("bsp", "stack", "float"):
            return False, "invalid layout"
        rc, _, err = run_cmd([YABAI, "-m", "space", "--layout", layout])
        return rc == 0, err

    if action == "cycle_layout":
        state = collect_state()
        cur = (state.get("focusedSpace") or {}).get("type", "bsp")
        nxt = {"bsp": "stack", "stack": "float"}.get(cur, "bsp")
        rc, _, err = run_cmd([YABAI, "-m", "space", "--layout", nxt])
        return rc == 0, err

    if action == "balance":
        rc, _, err = run_cmd([YABAI, "-m", "space", "--balance"])
        return rc == 0, err

    if action == "toggle_padding":
        run_cmd([YABAI, "-m", "space", "--toggle", "padding"])
        run_cmd([YABAI, "-m", "space", "--toggle", "gap"])
        return True, ""

    if action == "toggle_float":
        rc, _, err = run_cmd([YABAI, "-m", "window", "--toggle", "float", "--grid", "6:6:1:1:4:4"])
        return rc == 0, err

    if action == "toggle_zoom":
        rc, _, err = run_cmd([YABAI, "-m", "window", "--toggle", "zoom-fullscreen"])
        return rc == 0, err

    if action == "toggle_sticky":
        rc, _, err = run_cmd([YABAI, "-m", "window", "--toggle", "sticky", "--toggle", "pip"])
        return rc == 0, err

    if action == "focus_window":
        wid = body.get("id")
        sp = body.get("space")
        if not isinstance(wid, int) or wid <= 0:
            return False, "invalid window id"
        if isinstance(sp, int) and 1 <= sp <= 6:
            cur_state = collect_state()
            cur_idx = (cur_state.get("focusedSpace") or {}).get("index")
            if cur_idx != sp:
                run_cmd([SKHD, "-k", f"ctrl - {sp}"])
                time.sleep(0.22)
        rc, _, err = run_cmd([YABAI, "-m", "window", "--focus", str(wid)])
        return rc == 0, err

    if action == "toggle_window_float":
        wid = body.get("id")
        if not isinstance(wid, int) or wid <= 0:
            return False, "invalid window id"
        rc, _, err = run_cmd([YABAI, "-m", "window", str(wid), "--toggle", "float"])
        return rc == 0, err

    if action == "restart":
        run_cmd([YABAI, "--restart-service"], timeout=5)
        run_cmd([SKHD, "--restart-service"], timeout=5)
        time.sleep(0.6)
        return True, ""

    return False, f"unsupported action: {action}"


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        return

    def _send_json(self, code, data):
        raw = json.dumps(data, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self):
        if self.path == "/health":
            self._send_json(200, {"ok": True})
            return
        if self.path == "/state":
            self._send_json(200, collect_state())
            return
        self._send_json(404, {"ok": False, "error": "not found"})

    def do_POST(self):
        if self.path == "/sync":
            state = collect_state()
            self._send_json(200, {"ok": state.get("ok", False)})
            return
        if self.path == "/action":
            length = int(self.headers.get("Content-Length") or 0)
            if length <= 0 or length > 8192:
                self._send_json(400, {"ok": False, "error": "invalid body"})
                return
            try:
                body = json.loads(self.rfile.read(length).decode("utf-8"))
            except Exception:
                self._send_json(400, {"ok": False, "error": "invalid json"})
                return
            ok, err = execute_action(body if isinstance(body, dict) else {})
            state = collect_state()
            state["actionOk"] = ok
            if err and not ok:
                state["actionError"] = err
            self._send_json(200 if ok else 400, state)
            return
        self._send_json(404, {"ok": False, "error": "not found"})


def main():
    collect_state()
    server = ThreadingHTTPServer((HOST, PORT), Handler)
    server.daemon_threads = True
    server.serve_forever()


if __name__ == "__main__":
    main()
