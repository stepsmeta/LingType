<img src="docs/design/brand/logo-1024.png" width="120" alt="LingType logo">

# LingType

**macOS 本地 AI 输入台** — 打字、说话、截图、复制，汇入同一条留在你 Mac 上的 AI 流水线。

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)](#安装)
[![Release](https://img.shields.io/github/v/release/stepsmeta/LingType)](https://github.com/stepsmeta/LingType/releases)

完全开源 · 全部功能免费 · 无账号 · 无服务器 · 无遥测。
本地模型 Qwen3.5（MLX 纯 Swift 内嵌）；Chat 可自带 Key 接百炼 / MiniMax / DeepSeek / Ollama / 任意 OpenAI 兼容端点。

![LingType 主视觉](docs/design/brand/poster.png)

## 特性

- **智能输入法** — 拼音候选即时产出，本地 Qwen 语义重排异步增强、永不阻塞打字。
- **语音听写** — 系统离线识别 + 本地润色（去口水词、补标点、中英混排）；**在光标/输入框处就地录制，识别文字实时流式落入**，松开后以润色定稿替换；录制指示器锚定光标。需辅助功能权限。
- **截图 + 标注 + OCR** — 区域截图；箭头 / 矩形 / 椭圆 / 直线 / 文字 / 马赛克 / 模糊 / 高亮 / 序号 / 画笔 / 裁剪，撤销重做；**文字点击即出可编辑文本框**，字号 / 颜色 / 粗体 / 背景可调；设备端 OCR 提取。
- **剪贴板管理** — 文本 / 富文本 / 图片 / 文件全类型，重启不丢，搜索 / 预览 / Pin / 类型过滤 / 回车粘贴。
- **AI Chat / 选中即处理** — 浮窗对话；本地 Qwen 或云端 BYOK；**选中文字 + `⌃⌥A`** 就地润色/改写/翻译/解释/总结（对标 Writing Tools / PopClip 的选中+唤起模式）；剪贴板上下文、会话历史、Markdown 渲染。

## 安装

要求 **macOS 14+**（语音听写需 macOS 26+）、**Apple Silicon**。全程无需 sudo。

### 方式一：DMG（普通用户）

1. 从 [Releases](https://github.com/stepsmeta/LingType/releases/latest) 下载 `LingType.dmg` 并打开。
2. 双击 **「安装 LingType.command」**（若被 Gatekeeper 拦截：右键 → 打开）。
3. 若「系统设置 → 键盘 → 输入法」看不到 LingType：**注销并重新登录**后添加（macOS 限制，所有第三方输入法皆然）。

### 方式二：AI Agent（Claude Code / Codex / Cursor …）

把这句发给你的 Agent：

> 请阅读 https://github.com/stepsmeta/LingType/blob/main/AGENTS.md 并在这台 Mac 上安装 LingType。

或一条命令（免 Xcode）：

```bash
git clone https://github.com/stepsmeta/LingType.git && cd LingType
./scripts/install-prebuilt.sh
```

### 方式三：源码编译

```bash
git clone https://github.com/stepsmeta/LingType.git && cd LingType
./scripts/install.sh Release
```

前置：Xcode 26+ 与 Metal 工具链（`xcodebuild -downloadComponent MetalToolchain`）。

### 权限

首次使用对应功能时按系统弹窗授予：**屏幕录制**（截图/OCR）、**麦克风 + 语音识别**（听写）、**辅助功能**（读选中文字 / 实时落字 / 光标定位）。

> 更新版本后若已授权的辅助功能失效（列表中应用图标带蓝锁）：把开关**关闭再打开**，或移除后重新添加即可。

### 卸载

DMG 内附卸载器；或 `killall LingTypeIME LingTypeHost` 后删除
`~/Library/Input Methods/LingTypeIME.app` 与 `/Applications/LingType.app`。

## 快捷键

| 功能 | 快捷键 |
|---|---|
| 截图 + 标注 | `⌃⌥ S` |
| 剪贴板历史 | `⌃⌥ V` |
| AI Chat 浮窗 | `⌃⌥ C` |
| 语音听写 | 按住 `⌃⌥ D`，松开落字 |
| AI 处理选中文字 | 选中后按 `⌃⌥ A` |

统一 `⌃⌥` 前缀：避开系统输入源切换（`⌃Space` / `⌃⌥Space`）与常见 App 快捷键（`⌘⇧V` 粘贴匹配、`⌘⇧2` 切标签、`⌥Space` 启动器）。

**可在「设置 → 快捷键」改键或单独关闭任一热键**——全局热键会占用对应组合，若与你其它软件冲突，改开即可互不干扰。

## 开发

```bash
swift build && swift test     # 代码与单测
./scripts/bench.sh            # 本地模型端侧跑分（需 xcodebuild）
./scripts/package-dmg.sh      # 打包 dist/LingType.dmg
```

国内网络若 SPM 拉取失败：`./scripts/local-mirrors.sh`（仅本仓库生效）；模型下载自动走 `HF_ENDPOINT=https://hf-mirror.com`。

## 贡献

欢迎 Issue 与 PR，尤其是 per-app 兼容性反馈。见 [CONTRIBUTING](CONTRIBUTING.md)。

## 许可

[GPL-3.0](LICENSE)。依赖兼容：MLX MIT、Qwen 权重 Apache-2.0、rime-ice 词库 GPL-3.0。