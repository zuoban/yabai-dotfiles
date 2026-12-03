#!/usr/bin/env sh
# 通知本地控制桥刷新 ~/.local/state/metrix-bar/yabai/snapshot.json
curl -fsS -m 1 -X POST http://127.0.0.1:17429/sync >/dev/null 2>&1 || true
