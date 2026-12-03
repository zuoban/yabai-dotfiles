#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# macOS yabai + skhd + JankyBorders + Metrix.Bar 一键可迁移安装脚本
# 用法：
#   ./install.sh                           # 默认复制安装全部组件
#   ./install.sh --link                    # 使用软链接安装（适合 Git 同步修改）
#   ./install.sh --skip-brew               # 跳过 Homebrew 安装步骤
#   ./install.sh --metrix-token <TOKEN>    # 通过 Metrix.Bar 本地 API 自动导入看板
#   ./install.sh --metrix-url <URL>        # 自定义 Metrix.Bar 地址（默认 http://127.0.0.1:6387）
# ==============================================================================

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
MODE="copy"
SKIP_BREW=false
METRIX_URL="${METRIX_API_URL:-http://127.0.0.1:6387}"
METRIX_TOKEN="${METRIX_API_TOKEN:-}"
BACKUP_SUFFIX="$(date +%Y%m%d%H%M%S)"

while [ $# -gt 0 ]; do
  case "$1" in
    --link) MODE="link"; shift ;;
    --skip-brew) SKIP_BREW=true; shift ;;
    --metrix-token) METRIX_TOKEN="${2:-}"; shift 2 ;;
    --metrix-url) METRIX_URL="${2:-}"; shift 2 ;;
    -h|--help)
      sed -n '4,11p' "$0"
      exit 0
      ;;
    *) echo "未知参数: $1"; exit 1 ;;
  esac
done

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

info()  { printf "\033[1;34m==>\033[0m %s\n" "$*"; }
ok()    { printf "\033[1;32m✓\033[0m %s\n" "$*"; }
warn()  { printf "\033[1;33m!\033[0m %s\n" "$*"; }

if [ "$(uname -s)" != "Darwin" ]; then
  echo "仅支持 macOS。"
  exit 1
fi

# 1. 安装 Homebrew 依赖
if [ "$SKIP_BREW" = false ]; then
  if ! command -v brew >/dev/null 2>&1; then
    echo "未检测到 Homebrew，请先安装：https://brew.sh"
    exit 1
  fi
  info "安装依赖（yabai / skhd / borders / jq）..."
  brew list jq >/dev/null 2>&1 || brew install jq
  brew list asmvik/formulae/yabai >/dev/null 2>&1 || brew install asmvik/formulae/yabai
  brew list asmvik/formulae/skhd >/dev/null 2>&1 || brew install asmvik/formulae/skhd
  if ! brew list felixkratz/formulae/borders >/dev/null 2>&1; then
    brew trust --formula felixkratz/formulae/borders 2>/dev/null || true
    brew install felixkratz/formulae/borders
  fi
  brew pin yabai 2>/dev/null || true
  ok "依赖安装完成（已 pin yabai 防止误升级）"
fi

# 2. 部署配置文件（支持备份旧文件）
install_file() {
  local src="$1"
  local dst="$2"
  local exec_flag="${3:-false}"
  mkdir -p "$(dirname "$dst")"

  if [ -e "$dst" ] || [ -L "$dst" ]; then
    if [ "$MODE" = "link" ] && [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
      :
    elif [ -f "$dst" ] && cmp -s "$src" "$dst" 2>/dev/null; then
      :
    else
      mv "$dst" "${dst}.bak.${BACKUP_SUFFIX}"
      warn "已备份旧文件 -> ${dst}.bak.${BACKUP_SUFFIX}"
    fi
  fi

  if [ "$MODE" = "link" ]; then
    ln -sfn "$src" "$dst"
  else
    cp "$src" "$dst"
  fi

  if [ "$exec_flag" = "true" ]; then
    chmod +x "$src" "$dst"
  fi
}

info "部署配置文件到 ~/.config（模式: ${MODE}）..."
install_file "$REPO_DIR/config/yabai/yabairc"          "$HOME/.config/yabai/yabairc"          true
install_file "$REPO_DIR/config/yabai/yabai_bridge.py"  "$HOME/.config/yabai/yabai_bridge.py"  true
install_file "$REPO_DIR/config/yabai/sync_metrix.sh"   "$HOME/.config/yabai/sync_metrix.sh"   true
install_file "$REPO_DIR/config/yabai/cycle_layout.sh"  "$HOME/.config/yabai/cycle_layout.sh"  true
install_file "$REPO_DIR/config/yabai/shell.zsh"        "$HOME/.config/yabai/shell.zsh"        false
install_file "$REPO_DIR/metrix/yabai-control.bar"      "$HOME/.config/yabai/yabai-control.bar" false
install_file "$REPO_DIR/config/skhd/skhdrc"            "$HOME/.config/skhd/skhdrc"            false
install_file "$REPO_DIR/config/borders/bordersrc"      "$HOME/.config/borders/bordersrc"      true
[ -f "$REPO_DIR/docs/yabai-cheatsheet.png" ] && cp "$REPO_DIR/docs/yabai-cheatsheet.png" "$HOME/.config/yabai/yabai-cheatsheet.png"
ok "配置文件部署完成"

# 3. 写入 ~/.zshrc 引入维护函数（幂等）
ZSHRC="$HOME/.zshrc"
SOURCE_LINE='[ -f "$HOME/.config/yabai/shell.zsh" ] && source "$HOME/.config/yabai/shell.zsh"'
touch "$ZSHRC"
if ! grep -Fq '.config/yabai/shell.zsh' "$ZSHRC"; then
  printf '\n# yabai 维护函数（yabai-upgrade / yabai-fix-sa）\n%s\n' "$SOURCE_LINE" >> "$ZSHRC"
  ok "已在 ~/.zshrc 添加 yabai-upgrade / yabai-fix-sa"
else
  ok "~/.zshrc 已引入 shell.zsh，跳过"
fi

# 4. 开启 macOS 原生「切换到桌面 1~6」(Control + 1~6)
info "开启 macOS 原生「切换到桌面 1~6」系统快捷键（Control + 1~6）..."
python3 - <<'PY'
import plistlib, subprocess
try:
    raw = subprocess.check_output(["defaults", "export", "com.apple.symbolichotkeys", "-"])
    data = plistlib.loads(raw) if raw else {}
except Exception:
    data = {}
hotkeys = data.setdefault("AppleSymbolicHotKeys", {})
mapping = {"118": 18, "119": 19, "120": 20, "121": 21, "122": 23, "123": 22}
for hid, kc in mapping.items():
    hotkeys[hid] = {
        "enabled": True,
        "value": {"parameters": [65535, kc, 262144], "type": "standard"},
    }
p = subprocess.Popen(["defaults", "import", "com.apple.symbolichotkeys", "-"], stdin=subprocess.PIPE)
p.communicate(plistlib.dumps(data, fmt=plistlib.FMT_BINARY))
PY
/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u 2>/dev/null || true
ok "桌面 1~6 快捷键已激活"

# 5. 生成并加载本地控制桥 LaunchAgent（适配当前机器 $HOME 与 python3）
info "注册 Metrix.Bar 本地控制桥开机自启（127.0.0.1:17429）..."
PLIST_PATH="$HOME/Library/LaunchAgents/com.local.yabai-metrix-bridge.plist"
PYTHON_BIN="$(command -v python3)"
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/.local/state/metrix-bar/yabai"
cat > "$PLIST_PATH" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.local.yabai-metrix-bridge</string>
  <key>ProgramArguments</key>
  <array>
    <string>${PYTHON_BIN}</string>
    <string>${HOME}/.config/yabai/yabai_bridge.py</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>StandardErrorPath</key>
  <string>/tmp/yabai_metrix_bridge.err.log</string>
  <key>StandardOutPath</key>
  <string>/tmp/yabai_metrix_bridge.out.log</string>
</dict>
</plist>
EOF

UID_NUM="$(id -u)"
launchctl bootout "gui/$UID_NUM/com.local.yabai-metrix-bridge" 2>/dev/null || true
launchctl bootstrap "gui/$UID_NUM" "$PLIST_PATH"
ok "控制桥 LaunchAgent 已启动"

# 6. 启动 / 重启 yabai、skhd、borders 服务
info "启动 yabai / skhd / borders 服务..."
yabai --start-service 2>/dev/null || yabai --restart-service 2>/dev/null || true
skhd --start-service 2>/dev/null || skhd --restart-service 2>/dev/null || true
brew services restart felixkratz/formulae/borders 2>/dev/null || brew services start felixkratz/formulae/borders 2>/dev/null || true
sleep 1

# 7. 部署 Metrix.Bar 看板
if [ -n "$METRIX_TOKEN" ]; then
  info "通过 Metrix.Bar 本地 API 部署看板..."
  AUTH="Authorization: Bearer ${METRIX_TOKEN}"
  EXIST_ID="$(curl -fsS -H "$AUTH" "${METRIX_URL}/v0/dashboards" | jq -r '.dashboards[] | select(.dashboard_id == "yabai-control") | .id' | tail -n 1 || true)"
  if [ -n "$EXIST_ID" ]; then
    ETAG="$(curl -fsS -D - -o /dev/null -H "$AUTH" "${METRIX_URL}/v0/dashboards/${EXIST_ID}/source" | awk -F': ' 'tolower($1)=="etag"{gsub(/\r/,"",$2); print $2}')"
    curl -fsS -X PUT -H "$AUTH" -H "Content-Type: text/plain" -H "If-Match: ${ETAG}" \
      --data-binary "@$HOME/.config/yabai/yabai-control.bar" \
      "${METRIX_URL}/v0/dashboards/${EXIST_ID}/source" >/dev/null
    ok "已更新现有 Metrix.Bar 看板实例 (${EXIST_ID})"
  else
    NEW_ID="$(curl -fsS -X POST -H "$AUTH" -H "Content-Type: text/plain" \
      --data-binary "@$HOME/.config/yabai/yabai-control.bar" \
      "${METRIX_URL}/v0/dashboards" | jq -r '.id')"
    ok "已安装新的 Metrix.Bar 看板实例 (${NEW_ID})"
  fi
else
  warn "未提供 --metrix-token：请直接双击导入看板文件，或拖入 Metrix.Bar："
  echo "    open \"$HOME/.config/yabai/yabai-control.bar\""
fi

# 8. 环境检查提示
echo ""
info "安装完成！新机器请确认以下两项："
if grep -qi "accessibility" "/tmp/yabai_${USER}.err.log" 2>/dev/null || ! pgrep -x yabai >/dev/null 2>&1; then
  warn "请前往「系统设置 → 隐私与安全性 → 辅助功能」勾选 yabai 和 skhd，然后执行："
  echo "    yabai --restart-service && skhd --restart-service"
else
  ok "yabai 与 skhd 已正常运行"
fi
echo "  • 若需 Scripting Addition 高级功能（置顶/画中画/透明），关闭部分 SIP 后执行：yabai-fix-sa"
echo "  • 速查图：open \"$HOME/.config/yabai/yabai-cheatsheet.png\""
