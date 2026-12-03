# yabai Scripting Addition 维护函数（由 ~/.zshrc 自动引入）

yabai-fix-sa() {
  local yabai_bin hash
  yabai_bin="$(command -v yabai)" || { echo "未找到 yabai"; return 1; }
  hash="$(shasum -a 256 "$yabai_bin" | awk '{print $1}')"
  echo "$(whoami) ALL=(root) NOPASSWD: sha256:${hash} ${yabai_bin} --load-sa" \
    | sudo tee /private/etc/sudoers.d/yabai >/dev/null \
    && sudo visudo -cf /private/etc/sudoers.d/yabai \
    && yabai --restart-service \
    && echo "yabai sudoers updated and service restarted."
}

yabai-upgrade() {
  brew unpin yabai 2>/dev/null || true
  if ! brew upgrade asmvik/formulae/yabai; then
    brew pin yabai 2>/dev/null || true
    return 1
  fi
  if [ -f /private/etc/sudoers.d/yabai ]; then
    local yabai_bin hash
    yabai_bin="$(command -v yabai)"
    hash="$(shasum -a 256 "$yabai_bin" | awk '{print $1}')"
    if ! grep -Fq "sha256:${hash}" /private/etc/sudoers.d/yabai 2>/dev/null; then
      yabai-fix-sa
    else
      yabai --restart-service
    fi
  else
    yabai --restart-service
  fi
  brew pin yabai
}
