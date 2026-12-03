#!/usr/bin/env bash
set -euo pipefail

# 卸载 yabai + skhd + borders + Metrix.Bar 控制桥（不卸载 Homebrew 软件包本身）

UID_NUM="$(id -u)"
PLIST_PATH="$HOME/Library/LaunchAgents/com.local.yabai-metrix-bridge.plist"

echo "==> 停止后台服务..."
yabai --stop-service 2>/dev/null || true
skhd --stop-service 2>/dev/null || true
brew services stop felixkratz/formulae/borders 2>/dev/null || true
launchctl bootout "gui/$UID_NUM/com.local.yabai-metrix-bridge" 2>/dev/null || true
rm -f "$PLIST_PATH"

echo "==> 清理本地快照与控制桥日志..."
rm -rf "$HOME/.local/state/metrix-bar/yabai"
rm -f /tmp/yabai_metrix_bridge.out.log /tmp/yabai_metrix_bridge.err.log

echo "✓ 服务与控制桥已卸载。"
echo "  配置文件保留在 ~/.config/{yabai,skhd,borders}（如需彻底删除请手动 rm）。"
echo "  Metrix.Bar 中的 yabai 看板可在 Metrix.Bar 设置中直接移除。"
