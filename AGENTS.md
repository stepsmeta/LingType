# AGENTS.md — 让 AI Agent 在这台 Mac 上安装 LingType

本文件写给 AI 编码 Agent（Claude Code / Codex / Cursor / Gemini CLI / 任意 shell Agent）。
目标：在 Apple Silicon Mac 上完成 LingType（菜单栏宿主 + 输入法）的安装、验证与排障。
若你是被用户要求「安装 LingType」的 Agent：请按 **方式 A** 执行，并用「验证清单」自检。

## 项目是什么

- macOS 14+（语音听写需 macOS 26+），**仅 Apple Silicon**。
- 完全本地：无账号、无服务器、无遥测。本地模型 Qwen3.5-0.8B（MLX）。
- 安装产物只有两处（**不需要 sudo / 管理员密码**）：
  - `~/Library/Input Methods/LingTypeIME.app` — 输入法前端
  - `/Applications/LingType.app` — 菜单栏宿主（写不进去时自动退到 `~/Applications`）

## 方式 A：预构建二进制（推荐，无需 Xcode）

前置：网络可访问 `github.com`。约 13MB 下载。

```bash
git clone https://github.com/stepsmeta/LingType.git
cd LingType
chmod +x scripts/install-prebuilt.sh
./scripts/install-prebuilt.sh          # 默认 latest；可传版本 tag：./scripts/install-prebuilt.sh v0.8.0
```

脚本行为（可放心自动化）：
1. 从 GitHub Releases 下载 `LingType-Host.zip` + `LingType-IME.zip`
2. 安装到上述两处，清除 quarantine 属性
3. 调用 `LingTypeIME --register-input-source` 与 `--enable-input-source`
4. 启动宿主 App；最后打印输入源列表

成功标志：输出 `✅ 安装完成。`，且输入源列表包含 `com.lingtype.inputmethod.LingType.Hans`。

## 方式 B：从源码构建（需要 Xcode 26+）

前置：Xcode 26+、Metal Toolchain（`xcodebuild -downloadComponent MetalToolchain`）。

```bash
git clone https://github.com/stepsmeta/LingType.git
cd LingType
./scripts/install.sh Release           # 构建 + 签名 + 安装 + 生成 dist zip
./scripts/package-dmg.sh               # 可选：产出 dist/LingType.dmg
```

签名策略：优先本机 `Apple Development` 证书（TCC 授权可持久）；无证书回退 ad-hoc
（每次重装系统都会视为新应用，需重新授权屏幕录制等权限）。

## 验证清单

```bash
# 1. 宿主在运行
pgrep -x LingTypeHost

# 2. 文件就位
ls "$HOME/Library/Input Methods/LingTypeIME.app" /Applications/LingType.app

# 3. 输入法已注册
"$HOME/Library/Input Methods/LingTypeIME.app/Contents/MacOS/LingTypeIME" --list-input-sources
```

- 菜单栏应出现 LingType 图标（键位 + 灵犀电流）。
- 手动验收：切换输入法后打 `nihao` 出候选；`⌃⌥S` 截图；`⌃⌥V` 剪贴板；`⌃⌥C` Chat；
  选中文字按 `⌃⌥A` 就地 AI 处理；按住 `⌃⌥D` 语音听写。

## 权限（Agent 无法代授，必须由用户在 GUI 中点击）

| 功能 | 权限 | 授予位置 |
|---|---|---|
| 截图 / OCR（`⌃⌥S`） | 屏幕录制 | 系统设置 → 隐私与安全性 → 屏幕录制 |
| 语音听写 | 麦克风、语音识别 | 同上 → 麦克风 / 语音识别 |
| 读取选中文字、模拟粘贴、听写实时落字/光标定位 | 辅助功能 | 同上 → 辅助功能 |

首次触发功能时系统会弹窗；若用户已拒绝，需去系统设置手动勾选后**重启对应进程**
（`killall LingTypeHost LingTypeIME`，宿主会自动重开或让用户重开）。

## 已知限制与排障

| 现象 | 原因 / 处理 |
|---|---|
| 系统设置「键盘 → 输入法」看不到 LingType | macOS TIS 缓存；**注销并重新登录**后添加（所有第三方输入法皆然） |
| 首次截图/听写反复弹权限 | 分发签名变化导致 TCC 不认识新 cdhash；用稳定 Apple Development 签名安装，授权一次即可 |
| 已授权辅助功能仍提示未授权 | 辅助功能列表中 LingType 图标带**蓝色锁标** = 二进制已更新、旧授权失效。把开关**关闭再打开**；或点 "-" 移除后用 "+" 重新添加 `/Applications/LingType.app` |
| App 被 Gatekeeper 拦截 | 右键 → 打开；或 `xattr -dr com.apple.quarantine <app>`（安装脚本已自动执行） |
| 国内网络 SPM 拉取失败 | `./scripts/local-mirrors.sh`（仅本仓库生效）；模型下载自动走 `HF_ENDPOINT=https://hf-mirror.com` |
| 首次 AI 功能较慢 | 首次会下载本地模型（约 424MB）并编译 Metal shader，属正常冷启动 |

## 卸载

```bash
killall LingTypeIME LingTypeHost 2>/dev/null
rm -rf "$HOME/Library/Input Methods/LingTypeIME.app"
rm -rf /Applications/LingType.app "$HOME/Applications/LingType.app"
# 可选：彻底清除数据（剪贴板历史 / 用户词频 / Chat 记录 / 模型权重）
rm -rf "$HOME/Library/Application Support/LingType"
```

## 行为边界（请 Agent 遵守）

- 不要使用 sudo；不要修改系统级目录（`/Library/...`）。
- 不要替用户勾选 TCC 权限（`tccutil` 重置类操作也不要主动执行）。
- 不要删除用户已有数据目录，除非用户明确要求。
- 安装完成后向用户说明：注销重登（如需）与三项权限。