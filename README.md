# macOS yabai + Metrix.Bar 可迁移套件

一套开箱即用、零硬编码路径、同时兼容 **Apple Silicon** 与 **Intel Mac** 的平铺窗口管理套件，包含：

- **`yabai`**：BSP 自动平铺、常见工具/设置弹窗自动浮动、关窗自动接续焦点
- **`skhd`**：Vim 风格方向导航（Stack 堆叠自动翻栈）、原生兼容的 `Option + 1~6` 切桌面、一键零边距/浮窗贴边
- **`JankyBorders`**：当前聚焦窗口高亮柔和蓝色圆角边框
- **`Metrix.Bar` 原生看板**（`metrix/yabai-control.bar`）：菜单栏实时显示 `桌面号 · 布局 · 浮/全/顶`，弹出原生玻璃面板支持点选切桌面、切布局、聚焦/浮动窗口，内置**可搜索快捷键指南**

![快捷键速查图](docs/yabai-cheatsheet.png)

---

## 目录结构

```text
yabai-dotfiles/
├── install.sh                    # 一键安装脚本（支持 --link / --skip-brew / --metrix-token）
├── uninstall.sh                  # 一键停止并卸载后台服务与控制桥
├── config/
│   ├── yabai/
│   │   ├── yabairc               # yabai 主配置（自动适配 brew 路径）
│   │   ├── yabai_bridge.py       # 仅监听 127.0.0.1:17429 的白名单回环控制桥
│   │   ├── sync_metrix.sh        # 事件同步触发脚本
│   │   ├── cycle_layout.sh       # BSP -> STACK -> FLOAT 一键循环脚本
│   │   └── shell.zsh             # yabai-upgrade / yabai-fix-sa 维护函数
│   ├── skhd/
│   │   └── skhdrc                # 快捷键配置
│   └── borders/
│       └── bordersrc             # JankyBorders 聚焦边框样式
├── metrix/
│   └── yabai-control.bar         # Metrix.Bar 原生看板（含控制面板 + 快捷键速查页）
└── docs/
    └── yabai-cheatsheet.png      # 2x Retina 快捷键速查图
```

---

## 在新 Mac 上一键安装

### 1. 获取并运行安装脚本

```bash
git clone https://github.com/zuoban/yabai-dotfiles.git ~/yabai-dotfiles
cd ~/yabai-dotfiles

# 复制模式安装（或加 --link 使用软链接方便 Git 同步）
./install.sh
```

*(如果新 Mac 已安装并开启了 Metrix.Bar 本地 API，也可以直接带上 Token 自动导入看板：)*
```bash
./install.sh --metrix-token "<Metrix.Bar Agent 页的 Bearer Token>"
```

### 2. 授予辅助功能权限（新 Mac 首次必做）

1. 打开「**系统设置 → 隐私与安全性 → 辅助功能**」，勾选 **`yabai`** 和 **`skhd`**。
2. 终端执行重启：
   ```bash
   yabai --restart-service && skhd --restart-service
   ```

### 3. 导入 Metrix.Bar 看板（若安装时未传 `--metrix-token`）

确保已安装 [Metrix.Bar](https://metrix.bar/)，直接双击导入即可：
```bash
open ~/.config/yabai/yabai-control.bar
```

### 4. 可选：启用 Scripting Addition 高级功能

普通的平铺、切桌面、聚焦、缩放、浮窗、Metrix.Bar 看板**无需关闭 SIP**即可完整使用。  
如需跨桌面置顶（`Option + S`）、窗口透明度等高级特性：
1. 恢复模式执行：`csrutil enable --without fs --without debug --without nvram`
2. Apple Silicon 额外执行：`sudo nvram boot-args=-arm64e_preview_abi` 并重启
3. 执行维护命令写入免密校验并重启：`source ~/.zshrc && yabai-fix-sa`

---

## 日常维护

- **升级 yabai**：使用 `yabai-upgrade`（自动解除 pin → 升级 → 刷新 sudoers 哈希 → 重启 → 重新 pin）
- **一键重启全部组件**：按 `Control + Option + Command + R`
- **卸载服务**：运行 `./uninstall.sh`
