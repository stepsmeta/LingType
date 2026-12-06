<img src="docs/design/brand/logo-1024.png" width="120" alt="LingType logo">

# LingType

**中文创作者的本地 AI 输入台（macOS 专属 · Apple Silicon）。**

[品牌手册](docs/design/brand/brand.md) · [主视觉海报](docs/design/brand/poster.png)

打字、说话、截图、复制，四种输入汇入同一条 AI 加工流水线，**默认全部留在你的 Mac 上**。
完全开源（GPL-3.0）、全部功能免费、无账号、无服务器、无遥测。

> 五合一：智能输入法 × 语音听写 × 截图 OCR × 剪贴板管理 × BYOK Chat。
> 本地模型 Qwen3.5-0.8B（MLX 纯 Swift 内嵌）；云端模型自带 Key（百炼 / MiniMax / DeepSeek / 任意 OpenAI 兼容端点 / Ollama）。

## 功能（v0.1）

| 模块 | 能力 | 快捷键 |
|---|---|---|
| **智能输入法** | 拼音候选（本地词库即时产出）+ Qwen3.5 语义重排（异步增强，永不阻塞打字）；输入中按 `=` 就地问 AI | `=` |
| **语音听写** | 系统 SpeechAnalyzer 离线识别（macOS 26）+ Qwen 本地润色（去口水词/标点/中英混排）+ Mode 绑定 App 调语气 + 个人热词；**按住说话，松开落字** | 按住 `⌃⌥ D` |
| **截图 + 标注 + OCR** | 区域截图 + **专业标注编辑器**（箭头/矩形/椭圆/直线/文字/马赛克/模糊/高亮/序号/画笔/裁剪，撤销重做）+ 设备端 OCR + 贴图/复制/保存 | `⌘⇧ 2` |
| **剪贴板管理** | 全类型（文本/富文本/图片/文件）+ 持久化（重启不丢）+ 搜索 + 右栏预览 + Pin + 类型过滤 + 回车粘贴 | `⌘⇧ V` |
| **AI Chat** | Spotlight 浮窗；本地 Qwen3.5 或云端 BYOK 多厂商；选中文字即问、剪贴板上下文、会话历史、Markdown | `⌥ Space` |

**架构铁律**：轻量沙盒 IME 前端 + menu bar 宿主重后端，命名 Mach XPC 通信；LLM/ASR/OCR/剪贴板全在宿主进程；IME 无模型、无网络、无 TCC 权限。宿主未启动时 IME 纯词库照常打字。

## 安装

> 系统要求：macOS 14+（语音听写需 macOS 26+）、Apple Silicon。**全程不需要 sudo。**

### 方式一：DMG（普通用户）

1. 从 [Releases](https://github.com/stepsmeta/LingType/releases/latest) 下载 `LingType.dmg` 并打开。
2. 双击 **「安装 LingType.command」**（若被 Gatekeeper 拦截：右键 → 打开）。
   它会自动把输入法装到 `~/Library/Input Methods/`、宿主装到 `/Applications/`（失败自动退到 `~/Applications`），注册输入法并启动。
3. **若「系统设置 → 键盘 → 输入法」看不到 LingType：注销并重新登录**，再添加（macOS TIS 限制，所有第三方输入法皆然）。
4. 首次使用按提示授予权限（见下）。卸载：双击 DMG 内「卸载 LingType.command」。

### 方式二：AI Agent 安装（Claude Code / Codex / Cursor …）

把下面这句发给你的 Agent：

> 请阅读 https://github.com/stepsmeta/LingType/blob/main/AGENTS.md 并在这台 Mac 上安装 LingType。

Agent 会按 [AGENTS.md](AGENTS.md) 完成：下载预构建包（**无需 Xcode**）→ 安装 → 注册输入法 → 验证。也可以自己一条命令执行：

```bash
git clone https://github.com/stepsmeta/LingType.git && cd LingType
./scripts/install-prebuilt.sh            # 免编译；默认 latest，可传 tag：./scripts/install-prebuilt.sh v0.8.0
```

### 方式三：源码编译（开发者）

前置：Xcode 26+，以及 Metal 工具链 `xcodebuild -downloadComponent MetalToolchain`。

```bash
git clone git@github.com:stepsmeta/LingType.git && cd LingType
./scripts/install.sh Release             # 构建 + 签名 + 安装 IME 与 Host，并生成 dist zip
./scripts/package-dmg.sh                 # 可选：产出 dist/LingType.dmg（含一键安装器）
```

签名说明：脚本优先使用本机 `Apple Development` 证书（TCC 授权可持久）；无证书回退 ad-hoc（每次重装需重新授权）。

### 权限说明

| 功能 | 需要的权限 | 触发时机 |
|---|---|---|
| 截图 + OCR | 屏幕录制 | 首次 `⌘⇧2` |
| 语音听写 | 麦克风、语音识别 | 首次按住 `⌃⌥D` |
| 读选中文字作 Chat 上下文 / 自动粘贴 | 辅助功能 | 首次使用相关功能 |

### 卸载

DMG 内附卸载器；或手动：

```bash
killall LingTypeIME LingTypeHost 2>/dev/null
rm -rf "$HOME/Library/Input Methods/LingTypeIME.app" /Applications/LingType.app "$HOME/Applications/LingType.app"
# 可选，彻底清除数据：
rm -rf "$HOME/Library/Application Support/LingType"
```

## 开发

```bash
swift build && swift test        # 代码与单测（不涉及 Metal 的 target）
./scripts/bench.sh               # MLX 端侧跑分（必须 xcodebuild —— Metal shader 不支持 SwiftPM CLI）
./scripts/release.sh             # Developer ID 签名 + 公证发布
```

**实测性能（M1 Pro 16GB）**：Qwen3.5-0.8B-4bit 加载 2.6s、稳态首 token **34–68ms**、149–237 tok/s、权重内存 **424MB**。详见 [docs/research/04-m0-benchmark.md](docs/research/04-m0-benchmark.md)。

> **国内网络提示**：GitHub git 协议不可达时，运行 `./scripts/local-mirrors.sh` 把 SPM 依赖经 codeload tarball 做成本地镜像（仅本项目生效）；模型下载自动走 `HF_ENDPOINT=https://hf-mirror.com`。

## 文档

| 文档 | 内容 |
|---|---|
| [PRD](docs/design/PRD.md) | 产品定位、功能矩阵、交互规范、开源成本模型 |
| [架构](docs/architecture/ARCHITECTURE.md) | 双进程架构、XPC 协议、模块划分、风险登记册 |
| [路线图](docs/architecture/ROADMAP.md) | M0 验证 → M4 完整套件 |
| [调研 01](docs/research/01-models-and-inference.md) | Qwen 模型选型 / MLX 推理 / ASR / 微调 |
| [调研 02](docs/research/02-macos-system-tech.md) | IMK / SCK / 剪贴板 / 权限 / 分发 |
| [调研 03](docs/research/03-competitors-and-design.md) | 竞品矩阵 / 交互借鉴 / 差异化 |
| [跑分 04](docs/research/04-m0-benchmark.md) | M0 实机性能数据 + 环境坑记录 |

## 代码结构

```
Sources/
  LingTypeCore/    共享模型 · XPC 协议 · 剪贴板隐私 UTI · 快捷键中枢 · Keychain
  LingTypeEngine/  L0 传统输入引擎（演示词库；M1 接 librime）
  LingTypeAI/      本地 MLX 引擎 + OpenAI 兼容云客户端（SSE）+ Provider 预设
  ClipboardKit/    剪贴板监听/隐私过滤/安全粘贴事务
  CaptureKit/      ScreenCaptureKit 截图 + Vision 设备端 OCR
  VoiceKit/        SpeechAnalyzer 听写 + CGEvent 分块落字
  LingTypeIME/     IMK 输入法前端 + Glass 候选窗 + XPC 客户端 + `=` AI 模式
  LingTypeHost/    menu bar 宿主 + 各模块面板 + Chat/截图/语音编排 + XPC 服务
  LingTypeBench/   端侧推理跑分工具
```

## 路线图

- **M1**：librime 真实词库接入、个人词库编辑器、per-app 兼容表、微调 v1
- **M2**：语音润色（去口水词/中英混排）、Mode 绑定 App、候选栏内联剪贴板
- **M3**：剪贴板 Pinboards、Chat 上下文引用、选中即问 Review→Apply
- **M4**：标注画布、贴图 Pin、滚动截图、边写边译

## 许可证

[GPL-3.0](LICENSE)。依赖兼容：librime BSD-3、MLX MIT、Qwen 权重 Apache-2.0。
欢迎贡献，尤其是 per-app 兼容性反馈（见 [CONTRIBUTING](CONTRIBUTING.md)）。