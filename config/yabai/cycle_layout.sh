#!/usr/bin/env sh
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
current_type="$(yabai -m query --spaces --space 2>/dev/null | jq -r '.type // empty')"
case "$current_type" in
  bsp)   yabai -m space --layout stack ;;
  stack) yabai -m space --layout float ;;
  *)     yabai -m space --layout bsp ;;
esac
"$HOME/.config/yabai/sync_metrix.sh"
