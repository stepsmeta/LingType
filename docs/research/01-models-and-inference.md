# LingType 技术调研 01：模型选型与端侧推理

> 调研日期：2026-12-05
> 目标场景：macOS 离线智能输入法（Apple Silicon），本地键盘输入（多语言 / 联想预测 / 纠错）+ 本地语音输入，另支持云端模型 Chat。
> 数据来源：HuggingFace API（经 hf-mirror.com 镜像）、GitHub API、Qwen 官方模型卡、各厂商 API 实测探活。所有型号名、许可证、文件大小均为实测拉取，非训练记忆。

---

## 0. 结论速览（TL;DR）

| 层 | 推荐方案 | 备选 / 兜底 |
|---|---|---|
| 拼音→汉字主引擎 | **librime (BSD-3) + 自建词典 + n-gram**，不走 LLM | — |
| 联想 / 纠错 / 语境补全 | **Qwen3.5-0.8B MLX 4bit**（常驻，约 0.63 GB） | Qwen3-0.6B / Qwen3-1.7B（稠密，缓存行为更稳） |
| 高质量整句改写 | **Qwen3.5-2B MLX 4/8bit**（按需加载） | Qwen3.5-4B（仅高配机型） |
| 推理引擎 | **mlx-swift-lm 3.x 进程内嵌**（原生 `Qwen35.swift`） | llama.cpp/GGUF 作为跨平台兜底 |
| 语音输入 | **Qwen3-ASR-0.6B MLX 4bit + mlx-audio-swift** | Parakeet-TDT-0.6b-v3（纯英文/欧语更快）；whisper.cpp large-v3-turbo |
| 微调 | 云 GPU LoRA（LLaMA-Factory / Unsloth）→ 转 MLX | Mac 本地 LoRA 可行但慢 4.2× |
| 云端 Chat | 统一 OpenAI-compatible 抽象层 | 百炼 / MiniMax / DeepSeek 均已实测可用 |

**三条关键风险**（详见 §6）：
1. Qwen3.5 是 **Gated DeltaNet 混合线性注意力 + IMROPE**，llama.cpp 上 **KV cache 复用被静默禁用**，每次追问全量重算 prefill —— 对逐键触发的输入法是致命的，必须走 MLX 路线或退回 Qwen3 稠密。
2. Qwen3.5 词表 **248320**（Qwen3 为 151936），0.8B 档 embedding 占 ~32% 参数量，小模型「显存性价比」被稀释。
3. **rime-ice 词库是 GPL-3.0**，商业闭源产品不可直接打包，需自建或选 BSD/CC 授权词库。

---

## 1. Qwen 最新开源小参数模型（截至 2026-12）

### 1.1 系列现状

按 HuggingFace `Qwen` 组织仓库创建时间倒序实测，2026 年的发布节奏为：

| 时间 | 系列 | 说明 |
|---|---|---|
| 2026-02-16 ~ 03-03 | **Qwen3.5** | 主力开源世代，含 0.8B / 2B / 4B / 9B / 27B / 35B-A3B / 122B-A10B / 397B-A17B |
| 2026-04-15 ~ 04-21 | Qwen3.6 | 仅 35B-A3B / 27B，**无小尺寸** |
| 2026-08-05 ~ 08-24 | Qwen3.8 | 27B / 2.4T-A95B / Flash-Next，**无小尺寸** |
| 2026-12-03 | Qwen4-35B-A3B | 最新，**仅 35B-A3B，无小尺寸** |

> **结论：截至 2026-12-05，0.5B~8B 档位最新的开源系列仍是 Qwen3.5（2026-02 发布）。** Qwen3.6 / 3.8 / Qwen4 都只更新了中大型号，小尺寸没有跟进。不要误以为「Qwen4 出了就该用 Qwen4」——端侧根本没有对应档位。

### 1.2 Qwen3.5 小尺寸型号明细（实测 config.json）

| 型号 | HF 下载名 | 层数 | hidden | 词表 | 原生上下文 | 线性/全注意力层 | 许可证 |
|---|---|---|---|---|---|---|---|
| Qwen3.5-0.8B | `Qwen/Qwen3.5-0.8B` | 24 | 1024 | 248320 | **262144** | 18 / 6 | Apache-2.0 |
| Qwen3.5-2B | `Qwen/Qwen3.5-2B` | 24 | 2048 | 248320 | **262144** | 18 / 6 | Apache-2.0 |
| Qwen3.5-4B | `Qwen/Qwen3.5-4B` | 32 | 2560 | 248320 | **262144** | 24 / 8 | Apache-2.0 |
| Qwen3.5-9B | `Qwen/Qwen3.5-9B` | 32 | 4096 | 248320 | **262144** | 24 / 8 | Apache-2.0 |

- Base 版同样开源：`Qwen/Qwen3.5-0.8B-Base`、`Qwen/Qwen3.5-2B-Base`、`Qwen/Qwen3.5-4B-Base`、`Qwen/Qwen3.5-9B-Base`（均 Apache-2.0）。**做输入法专用微调建议从 Base 起步**，可避开 Instruct 的对话/思考对齐包袱。
- ModelScope 同名仓库可直接 `modelscope download --model Qwen/Qwen3.5-0.8B`（国内下载更快）。
- **注意：Qwen3.5 全系是原生多模态**（`pipeline_tag: image-text-to-text`，架构 `Qwen3_5ForConditionalGeneration`，自带 vision encoder）。纯文本输入法场景应当**只加载 text 部分**，GGUF 里对应剥离 `mmproj-*.gguf`，可省 0.12~0.21 GB。

#### 架构要点（影响工程决策）
- **Gated DeltaNet 混合注意力**：每 4 层中 3 层线性注意力 + 1 层全注意力（`full_attention_interval: 4`）。长上下文的 KV cache 增长远慢于纯 Transformer，理论上非常适合长文档语境。
- **MTP（Multi-Token Prediction）**：`mtp_num_hidden_layers: 1`，权重内置，可做自投机解码加速。SGLang 用 `--speculative-algo NEXTN`。
- **IMROPE**（`mrope_interleaved: true`）：这是 llama.cpp 缓存问题的根因，见 §3.4。
- **201 种语言与方言**（官方模型卡明示），多语言能力显著强于 Qwen3 世代。

#### 小模型能力参考（官方模型卡，Non-Thinking 模式）

| 基准 | Qwen3-1.7B | Qwen3-4B-2507 | **Qwen3.5-0.8B** | **Qwen3.5-2B** |
|---|---|---|---|---|
| MMLU-Pro | 40.2 | 69.6 | 29.7 | 55.3 |
| MMLU-Redux | 64.4 | 84.2 | 48.5 | 69.2 |
| C-Eval（中文） | 61.0 | 80.2 | 46.4 | 65.2 |
| MMMLU（多语言） | 46.7 | 64.9 | 34.1 | 56.9 |
| IFEval（指令遵循） | 68.2 | 83.4 | 52.1 | 61.2 |

> 解读：**Qwen3.5-2B ≈ 老 Qwen3-4B 的八成能力，但体积只有一半**；Qwen3.5-0.8B 通用知识弱（MMLU-Pro 仅 29.7），**不适合当通用问答模型，但做「窄任务微调」（补全/纠错）完全够用**——这类任务靠的是领域微调而非世界知识。IFEval 52.1 说明裸模型指令遵循一般，更加印证「必须微调 + 约束解码」。

### 1.3 上一代 Qwen3 稠密小模型（重要兜底）

| 型号 | 下载名 | 上下文 | 词表 | 许可证 | 备注 |
|---|---|---|---|---|---|
| Qwen3-0.6B | `Qwen/Qwen3-0.6B` | 40960 | 151936 | Apache-2.0 | 纯文本稠密，生态最成熟 |
| Qwen3-1.7B | `Qwen/Qwen3-1.7B` | 40960 | 151936 | Apache-2.0 | 同上 |
| Qwen3-4B-Instruct-2507 | `Qwen/Qwen3-4B-Instruct-2507` | 262144 | 151936 | Apache-2.0 | 非思考版，延迟友好 |
| Qwen3-8B | `Qwen/Qwen3-8B` | 40960 | 151936 | Apache-2.0 | 端侧偏重 |

**为什么保留 Qwen3 兜底**：稠密标准 attention + 标准 RoPE，llama.cpp / CoreML / 缓存复用的支持都极其成熟，不存在 §3.4 的坑。若 Qwen3.5 在实机延迟测试中不达标，Qwen3-0.6B/1.7B 是低风险回退项。

### 1.4 输入法档位推荐

**主推 Qwen3.5-0.8B（4bit 量化，常驻内存约 0.63 GB）**，理由：
- 首 token 延迟与参数量近似线性，0.8B 是 <100ms 目标的现实上限；
- 201 语言覆盖满足多语言输入；
- Apache-2.0，商用无忧；
- 已有高质量 MLX 4bit 社区量化（`mlx-community/Qwen3.5-0.8B-4bit`，月下载 8 万+，是被验证过的路径）。

**分级加载策略**：0.8B 常驻做候选/纠错；用户主动触发「润色/改写/翻译」时再按需加载 2B。**不要让 2B 常驻**——输入法是全系统常驻进程，内存占用会被用户直接感知。

---

## 2. 语音识别（ASR）方案

### 2.1 Qwen3-ASR：已开源，且是本项目最优解

**是的，Qwen3-ASR 完全开源，Apache-2.0。**

| 型号 | HF 下载名 | 能力 |
|---|---|---|
| Qwen3-ASR-0.6B | `Qwen/Qwen3-ASR-0.6B` | 30 语言 + 22 中文方言，流式/离线统一 |
| Qwen3-ASR-1.7B | `Qwen/Qwen3-ASR-1.7B` | 同上，精度 SOTA 级 |
| Qwen3-ForcedAligner-0.6B | `Qwen/Qwen3-ForcedAligner-0.6B` | 11 语言时间戳强制对齐（≤5 分钟音频） |

- 另有 transformers 原生格式 `Qwen/Qwen3-ASR-0.6B-hf` / `-1.7B-hf`（2026-06 追加）。
- 官方推理框架 `qwen-asr`（PyPI）+ [QwenLM/Qwen3-ASR](https://github.com/QwenLM/Qwen3-ASR)，支持 vLLM 批推理、异步服务、**流式推理**、时间戳。
- 支持语种含 zh/en/yue/ja/ko/de/fr/es/pt/ru/ar/th/vi/id/it/tr/hi 等 30 种，外加四川话、粤语、吴语、闽南语等 22 种中文方言。**方言能力是 Whisper 系完全没有的差异化优势。**

#### 关键基准（官方模型卡，WER ↓，越低越好）

| 数据集 | Whisper-large-v3 | Qwen3-ASR-0.6B | Qwen3-ASR-1.7B |
|---|---|---|---|
| Librispeech clean / other | 1.51 / 3.97 | 2.11 / 4.55 | **1.63 / 3.38** |
| WenetSpeech net / meeting（中文） | 9.86 / 19.11 | **5.97 / 6.88** | **4.97 / 5.88** |
| AISHELL-2（中文） | 5.06 | 3.15 | **2.71** |
| SpeechIO（中文真实场景） | 7.56 | 3.44 | **2.88** |
| Fleurs-zh | 4.09 | 2.88 | **2.41** |
| CV-yue（粤语） | 16.23 | 9.50 | **7.57** |
| KeSpeech（中文方言） | 28.79 | 7.08 | **5.10** |

> **决定性结论：中文场景 Qwen3-ASR-0.6B 大幅碾压 Whisper-large-v3**（WenetSpeech 5.97 vs 9.86，SpeechIO 3.44 vs 7.56），而且参数量只有 0.6B vs 1.55B。英文略逊于 whisper large-v3 但差距很小。**对以中文为主的输入法，这是明确的最优选。**

#### 流式 vs 离线的精度代价（官方数据）

| 模型 | 模式 | Librispeech | Fleurs-en | Fleurs-zh | 平均 |
|---|---|---|---|---|---|
| Qwen3-ASR-0.6B | 离线 | 2.11 / 4.55 | 4.39 | 2.88 | 3.48 |
| Qwen3-ASR-0.6B | **流式** | 2.54 / 6.27 | 5.38 | 3.40 | **4.40** |
| Qwen3-ASR-1.7B | 离线 | 1.63 / 3.38 | 3.35 | 2.41 | 2.69 |
| Qwen3-ASR-1.7B | **流式** | 1.95 / 4.51 | 4.02 | 2.84 | **3.33** |

> 流式约损失 0.9 个 WER 点。**推荐交互设计：流式出「灰色临时字幕」给用户即时反馈，松手/静音后用离线模式对同一段音频重跑一次做最终定稿**——兼得即时性与准确率，这是 Whisper 生态做不到而 Qwen3-ASR 单模型双模式天然支持的。

### 2.2 Qwen-Omni 小尺寸情况

实测 Qwen 组织下 Omni 全部仓库：

| 型号 | 发布 | 端侧可行性 |
|---|---|---|
| `Qwen/Qwen2.5-Omni-3B` | 2025-03 | 最小的 Omni，但已老旧 |
| `Qwen/Qwen2.5-Omni-7B` | 2025-03 | 偏重 |
| `Qwen/Qwen3-Omni-30B-A3B-Instruct` | 2025-09 | MoE，激活 3B 但总权重 30B，**内存装不下常驻输入法** |
| `Qwen/Qwen3-Omni-30B-A3B-Thinking` / `-Captioner` | 2025-09 | 同上 |

> **结论：Omni 线不适合输入法。** Qwen3-Omni 最小就是 30B-A3B，磁盘/内存占用远超预算；Qwen2.5-Omni-3B 虽能跑但已被 Qwen3-ASR 全面超越。**正确做法是用专用的 Qwen3-ASR-0.6B，而不是通用 Omni 大模型。**

### 2.3 Mac 本地 ASR 横向对比

| 方案 | 规模 | 中文质量 | 英文质量 | 速度 | 流式 | Swift 集成 | 许可证 |
|---|---|---|---|---|---|---|---|
| **Qwen3-ASR-0.6B (MLX 4bit)** | 0.6B | ★★★★★ | ★★★★ | 快 | ✅ 原生 | ✅ mlx-audio-swift | Apache-2.0 |
| Qwen3-ASR-1.7B (MLX 8bit) | 1.7B | ★★★★★ | ★★★★★ | 中 | ✅ 原生 | ✅ 同上 | Apache-2.0 |
| whisper.cpp large-v3-turbo | 809M | ★★★ | ★★★★★ | 快（Metal/CoreML） | 分块伪流式 | C API 桥接 | MIT |
| SenseVoice-Small | ~234M | ★★★★ | ★★★★ | **极快**（非自回归） | 需自行分块 | ✅ mlx-audio-swift | 见上游 |
| Parakeet-TDT-0.6b-v3 (MLX) | 0.6B | ✗ 不支持中文 | ★★★★★ | **极快**（TDT 转录器） | ✅ 缓冲流式 | ✅ mlx-audio-swift | CC-BY-4.0 |

现成权重：
- `mlx-community/Qwen3-ASR-0.6B-4bit` / `-8bit`（8bit 月下载 17 万，社区主流选择）
- `mlx-community/parakeet-tdt-0.6b-v3`（月下载 317 万，欧语系强者，**v3 支持 25 种欧洲语言但不含中文**）
- `ggml-org/Qwen3-ASR-1.7B-GGUF`（官方 GGUF，whisper.cpp 生态可接）
- SenseVoice 上游 [QwenAudio/SenseVoice](https://github.com/QwenAudio/SenseVoice)（9.8k stars，仍活跃）

> **Parakeet 不能作为主方案**——它不支持中文。可作为「纯英文输入」的加速旁路，但为一个语种维护第二条 ASR 链路，收益不抵复杂度，**建议一期不做**。

### 2.4 推荐语音链路

```
麦克风 → SileroVAD / SmartTurn（端点检测）
       → Qwen3-ASR-0.6B-4bit 流式（临时字幕，灰字）
       → 静音判定后离线重跑（最终定稿）
       → 交给 Qwen3.5-0.8B 做标点/纠错/顺滑
       → 上屏
```

全部可在 **mlx-audio-swift** 内完成（见 §3.3），无需 Python 常驻进程。

---

## 3. Apple Silicon 端侧推理引擎

### 3.1 三条路线总览

| 维度 | **MLX / mlx-swift-lm** | llama.cpp / GGUF | CoreML |
|---|---|---|---|
| Swift 进程内嵌 | ✅ **原生 Swift Package** | ⚠️ C/C++ 桥接 | ✅ 原生 |
| Qwen3.5 支持 | ✅ 原生 `Qwen35.swift` | ✅ 官方 GGUF | ❌ 需自行转换，混合架构极难 |
| 首 token 延迟 | 优（Metal 直调，无 IPC） | 良（若走 server 有 HTTP 开销） | 优（ANE 加速） |
| 内存控制 | 精细，可量化/分层卸载 | 精细，mmap 友好 | 编译期固定，不灵活 |
| 量化 | 3/4/5/6/8bit 齐全 | K-quants / IQ 系列最丰富 | 有限 |
| LoRA 热加载 | ✅ 支持 | ✅ 支持 | ❌ 需重新编译模型 |
| 转换/维护成本 | **低**（社区权重现成） | 低 | **高**（GDN+MTP 几乎无法转） |
| 跨平台复用 | ❌ 仅 Apple | ✅ 全平台 | ❌ 仅 Apple |

### 3.2 MLX Swift：可以直接在 Swift App 内嵌推理 ✅

**这是本次调研最重要的确认。** [`ml-explore/mlx-swift-lm`](https://github.com/ml-explore/mlx-swift-lm)（886 stars，2026-12-04 仍在更新）实测仓库树包含：

```
Libraries/MLXLLM/Models/Qwen35.swift        ← 1581 行完整实现
Libraries/MLXLLM/Models/Qwen35MTP.swift     ← MTP 投机解码
Libraries/MLXLLM/Models/Qwen35MoE.swift
Libraries/MLXVLM/Models/Qwen35.swift        ← 多模态版
IntegrationTesting/.../Qwen35CheckpointIntegrationTests.swift
```

`Qwen35.swift` 内含 `Qwen35GatedDeltaNet`、`Qwen35Attention`、`Qwen35SparseMoeBlock` 等完整模块——**混合线性注意力已在 Swift 侧原生实现，不需要 Python 侧车进程**。

其他对本项目有用的库：
- `MLXGuidedGeneration`：**语法约束生成（JSON Schema / EBNF）**——可用来强制模型只输出合法汉字候选，杜绝幻觉串码，对输入法极其关键。
- `MLXEmbedders` / `MLXRerankers`：候选重排序。
- `MLXFoundationModels`：把 MLX 模型桥接进 Apple `FoundationModels.LanguageModel`（需 macOS 27 SDK）。
- 内置 **LoRA 与全量微调支持（含量化模型）**。

接入方式（README 实测，当前 3.x）：
```swift
.package(url: "https://github.com/ml-explore/mlx-swift-lm", .upToNextMinor(from: "3.32.3")),
.package(url: "https://github.com/huggingface/swift-huggingface", from: "0.9.0"),
.package(url: "https://github.com/huggingface/swift-transformers", from: "1.3.0"),
```
> 注意 3.x 是**破坏性大版本**（tokenizer/downloader 解耦），网上旧教程多为 2.x API，勿照抄。

### 3.3 mlx-audio-swift：语音也能纯 Swift 内嵌 ✅

[`Neywa-Labs/mlx-audio-swift`](https://github.com/Neywa-Labs/mlx-audio-swift)（826 stars，2026-11-20 更新）实测 STT 模型目录含 **30 个模型族**，其中与本项目相关：

```
Sources/MLXAudioSTT/Models/Qwen3ASR/{Qwen3ASR,Qwen3ASRConfig,Qwen3ForcedAligner}.swift
Sources/MLXAudioSTT/Models/Parakeet/    (8 files)
Sources/MLXAudioSTT/Models/SenseVoice/  (5 files)
Sources/MLXAudioSTT/Models/Whisper/
Sources/MLXAudioSTT/Streaming/{StreamingEncoder,StreamingInferenceSession,IncrementalMelSpectrogram}.swift
Sources/MLXAudioVAD/Models/{SileroVAD,FSMNVAD,SmartTurn}/
```

Qwen3ASR 的 Swift README 明确给出流式 API：
```swift
let model = try await Qwen3ASRModel.fromPretrained("mlx-community/Qwen3-ASR-0.6B-4bit")
for try await event in model.generateStream(audio: audio, language: "English") {
    switch event {
    case .token(let t): print(t, terminator: "")
    case .result(let r): print(r.text)
    case .info: break
    }
}
```

> **意味着 LLM 与 ASR 可以共用同一套 MLX Swift 运行时和同一块 Metal 内存池，全部塞进输入法进程（或其 XPC 辅助进程），彻底摆脱 Python 依赖。** 这对安装包体积、启动速度、App Store 分发都是决定性的好处。

### 3.4 ⚠️ llama.cpp 上的 Qwen3.5 陷阱（实测 issue）

来自 [ggml-org/llama.cpp](https://github.com/ggml-org/llama.cpp) 真实 open issue：

**Issue #32316 — “cache reuse disabled for IMROPE models (Qwen3.5), full re-prefill on every follow-up”**（2026-11-15，Mac/Metal 复现）
```
W srv load_model: cache_reuse is not supported by this context, it will be disabled
```
根因链：`LLAMA_ARCH_QWEN35 → LLAMA_ROPE_TYPE_IMROPE` → `n_pos_per_embd()` 返回 4 → `get_can_shift()` 失败 → KV cache 无法移位复用。报告者在 M1 Max 上 ~20K tokens 每轮重算 42–48 秒。

**Issue #32212 类 — “draft-model speculative decoding ~2.2–2.4× slower on Qwen3.5 (Gated DeltaNet hybrid)”**（2026-11-22）：混合架构上传统 draft-model 投机解码反而更慢。

> **对输入法的含义**：输入法是「每敲一个键就带上下文追问一次」的极端增量场景，KV cache 复用是命脉。**llama.cpp + Qwen3.5 的组合在当前版本下不可用于生产**。
> 应对：① 首选 MLX 路线（Swift 侧自己管理 `ArraysCache`，不受此限制）；② 若必须用 llama.cpp，则退回 **Qwen3 稠密模型**（标准 RoPE，缓存复用正常）；③ 关注上述 issue 修复进度。

### 3.5 CoreML 路线评估

**不推荐作为主路线。** Qwen3.5 的 Gated DeltaNet 递归状态更新 + MTP + IMROPE 在 coremltools 转换中缺乏算子支持，需大量自定义算子与手写 state 管理，工程量极高且每次模型更新都要重来。CoreML 的价值在 ANE 低功耗，但对 0.8B 这种规模，Metal 上的 MLX 已经足够快，收益不抵成本。

**可考虑的局部用法**：把 VAD（Silero）、小型 n-gram 重排器等固定小网络转 CoreML 跑 ANE，省电；主 LLM 仍走 MLX。社区已有 `FluidInference/qwen3-asr-0.6b-coreml` 可参考，但下载量极低（127），成熟度存疑。

### 3.6 <100ms 首 token 的工程组合建议

纯靠模型选型达不到 100ms，必须配合系统设计：

1. **进程常驻 + 模型预加载**：输入法辅助进程随登录启动，模型常驻，杜绝冷启动。
2. **进程内嵌而非 HTTP**：用 mlx-swift-lm 直接调用，省掉 llama-server 的 HTTP/JSON 往返（本机也有数毫秒~十几毫秒抖动）。
3. **短上下文**：候选预测只喂最近 1~2 句（<256 tokens），**绝不要把 262144 的上下文能力用满**。prefill 时间与 token 数成正比。
4. **前缀缓存复用**：同一句话内逐键追加，复用已有 KV/递归状态，只 prefill 增量 token。这是 MLX 相对 llama.cpp 的核心优势。
5. **MTP 自投机**：`Qwen35MTP.swift` 已就绪，一次前向出多 token，适合一次性生成多个候选词。
6. **约束解码**：`MLXGuidedGeneration` 限定输出字符集，减少无效 token。
7. **分级降级**：LLM 未在 ~80ms 内返回 → 立即展示 librime 的传统候选，LLM 结果晚到再异步插入。**永远不要让 LLM 阻塞按键上屏。**

> 现实预期：0.8B-4bit 在 M 系列上短 prompt 的首 token 通常可达数十毫秒量级，但**具体数值必须实机 benchmark**（本次调研为文献/源码核实，未做硬件跑分）。建议把「M1 8GB 最低配机型」作为性能基线机器。

---

## 4. 微调路线与拼音转换架构

### 4.1 LoRA/QLoRA 可行性

**任务特性**：输入法语境补全 / 纠错 / 拼音转汉字，都是**窄域、短序列、强格式**任务，不需要注入世界知识，LoRA（rank 8~32）足矣，无需全参微调。

#### Mac 本地微调（实测数据）

[mlx-lm issue #2050](https://github.com/ml-explore/mlx-lm) 给出了在 **M4 Pro / Qwen3.5-0.8B / seq=82 / fp32** 的实测：

| 路径 | 每步耗时 |
|---|---|
| `gated_delta_ops`（当前训练路径，纯 ops 顺序循环） | **1628 ms/step** |
| 带反向的自定义 kernel（提案中，尚未合并） | 387 ms/step（4.2×  faster） |
| torch-MPS 等价实现 | 853 ms/step |

根因：`mx.value_and_grad` 对 `gated_delta_update(use_kernel=True)` 抛 `[Primitive::vjp] Not implemented for CustomKernel`，因此 `qwen3_5.py` 里 `use_kernel = not self.training`，**训练时强制回落到慢速 Python 顺序路径**。

> **结论：Mac 上微调 Qwen3.5 技术上可行（有可微的 ops 回退路径），但慢 4.2 倍，只适合小规模验证/调试，不适合正式训练。**
> 若想本地训练顺畅，**Qwen3 稠密模型没有这个问题**——这是保留 Qwen3 兜底的又一理由。

#### 推荐微调流程

```
数据构造（拼音-汉字对齐语料 / 真实错字对 / 上文-下文补全对）
  → 云 GPU（单卡 4090/A10 即可跑 0.8B~2B QLoRA）
     LLaMA-Factory 或 Unsloth，从 Qwen3.5-*-Base 起步
  → 合并 LoRA → 转 MLX（mlx_lm.convert 量化 4bit）
  → 端侧用 mlx-swift-lm 加载（或直接挂 LoRA adapter 热切换）
```

- 消费级设备：**16GB Mac 可跑 0.8B 的 LoRA 验证**；24GB+ 可尝试 2B。正式训练建议租云 GPU，成本极低（0.8B 级别数小时即可收敛）。
- **个性化增量**：端侧可用 mlx-swift-lm 的 LoRA 能力，基于用户输入习惯训练一个极小的个人 adapter（几十 MB），实现「越用越懂你」且不上传隐私数据——这是本产品对抗大厂输入法的核心卖点。

### 4.2 拼音→汉字：LLM 还是 n-gram？

**明确结论：拼音→汉字的「主转换」必须用传统 n-gram + 词典，不要用 LLM。**

| 维度 | 传统 n-gram + 词典（librime） | LLM 直接生成 |
|---|---|---|
| 延迟 | **<1ms** | 数十~数百 ms |
| 确定性 | **完全确定，可复现** | 有随机性，可能生造词 |
| 逐键增量 | **天然支持**（音节切分即时更新） | 每次重算，成本高 |
| 生僻词/人名/专业词 | 词典可控，用户可加词 | 容易漏或幻觉 |
| 内存 | 几十 MB | 数百 MB~GB |
| 长句语义消歧 | 弱（局部窗口） | **强** |
| 上下文理解 | 无 | **强** |

拼音转汉字本质是**受约束的音节格解码**，搜索空间由拼音严格限定，n-gram + Viterbi 就能做到又快又准；LLM 在这里是「用大炮打蚊子」，还引入了不确定性和延迟。

### 4.3 推荐混合架构

```
┌─ 第 0 层：librime（BSD-3-Clause）───────────────┐
│  音节切分 → 词典匹配 → n-gram Viterbi           │
│  产出 Top-N 候选，<1ms，永远先上屏               │
└────────────────┬───────────────────────────────┘
                 │ 候选列表 + 上文末尾 1~2 句
┌─ 第 1 层：Qwen3.5-0.8B（MLX 4bit，常驻）────────┐
│  ① 候选重排：结合上文语义给 Top-N 重新打分       │
│  ② 联想预测：预测下一个词/短语                   │
│  ③ 纠错：整句错别字/语法修正                     │
│  约束解码限定输出，超时即放弃                    │
└────────────────┬───────────────────────────────┘
┌─ 第 2 层：Qwen3.5-2B（按需加载）────────────────┐
│  用户主动触发：润色 / 改写 / 翻译 / 扩写         │
└────────────────┬───────────────────────────────┘
┌─ 第 3 层：云端 Chat（用户配置 API Key）─────────┐
│  百炼 / MiniMax / DeepSeek / 自定义 endpoint     │
└────────────────────────────────────────────────┘
```

**核心原则：LLM 只做「重排与增强」，不做「从零生成」。** 传统引擎保证下限（永远有候选、永远不卡），LLM 提升上限（语义更准）。

#### ⚠️ 词库许可证陷阱（务必注意）

| 组件 | 许可证 | 商用闭源可用性 |
|---|---|---|
| [rime/librime](https://github.com/rime/librime) | **BSD-3-Clause** | ✅ 可用（4.7k stars，2026-11-30 仍活跃） |
| [iDvel/rime-ice（雾凇拼音）](https://github.com/iDvel/rime-ice) | **GPL-3.0** | ❌ **传染性，不可直接打包进闭源商业产品** |
| [rime/librime-predict](https://github.com/rime/librime-predict) | BSD-3-Clause | ✅ 可用（但 2024-11 后未更新） |

> rime-ice 是最流行的现成简体词库（20.5k stars），很多教程会直接推荐它——**但它是 GPL-3.0，LingType 若闭源商用则不能用**。
> 应对：① 自建词库（从 CC0/公有领域语料统计词频）；② 采购商业词库授权；③ 使用明确 BSD/MIT/CC-BY 授权的词库；④ 若产品愿意开源则无此限制。**这是必须在立项阶段就拍板的法务问题。**

---

## 5. 云端 Chat 接入（OpenAI 兼容抽象）

### 5.1 实测探活结果

以下 endpoint 于 2026-12-05 实际 POST 测试，**均返回 401 鉴权错误（而非 404）**，证明路径存在且服务在线：

| 厂商 | Base URL | 实测响应 |
|---|---|---|
| **阿里百炼（北京）** | `https://dashscope.aliyuncs.com/compatible-mode/v1` | 401 `You didn't provide an API key...Bearer auth` |
| **阿里百炼（新加坡/国际）** | `https://dashscope-intl.aliyuncs.com/compatible-mode/v1` | 401 `No API-key provided.` |
| **MiniMax** | `https://api.minimaxi.com/v1` | 401 `login fail: Please carry the API secret key...(1004)` |
| **DeepSeek** | `https://api.deepseek.com`（亦支持 `/v1`） | 401 `Authentication Fails (governor)` |

> 注：旧的 `api.minimax.chat/v1/text/chatcompletion_v2` 返回 404，**应使用 `api.minimaxi.com/v1/chat/completions` 这一 OpenAI 兼容路径**。

### 5.2 统一抽象设计

四家均可用同一套 `POST {base_url}/chat/completions` + `Authorization: Bearer <key>` + SSE 流式，抽象层只需暴露三个字段：

```
Provider { name, baseURL, apiKey, defaultModel, quirks }
```

需要注意的差异点（quirks）：

| 差异 | 说明 | 处理 |
|---|---|---|
| **错误信封不一致** | 百炼/DeepSeek 用 `{"error":{...}}`；**MiniMax 用 `{"type":"error","error":{...},"http_code":"401"}`** | 解析器需兼容两种结构，并读 `request_id` 便于排障 |
| 区域 endpoint | 百炼北京 / 新加坡两套域名，Key 不通用 | UI 让用户选区域 |
| 思考模式开关 | Qwen 系用 `extra_body: {"enable_thinking": false}` | **Chat 默认关闭思考**，输入法场景要低延迟 |
| 采样参数默认值 | Qwen3.5 官方建议 `temperature=1.0, top_p=0.95, presence_penalty=1.5, top_k=20` | 按 provider 存预设 |
| 模型列表 | 各家 `/v1/models` 均需鉴权 | 允许用户手填模型名，不强制拉列表 |

**建议**：直接复用 OpenAI 官方 Swift SDK 或自写薄封装（URLSession + SSE），把 provider 做成可增删的配置项，用户自带 Key（BYOK）。这样新增任何 OpenAI 兼容厂商（含本地 Ollama / LM Studio）零成本。

---

## 6. 风险清单与缓解

| # | 风险 | 严重度 | 缓解措施 |
|---|---|---|---|
| 1 | **llama.cpp 对 Qwen3.5 禁用 KV cache 复用**（IMROPE，issue #32316），逐键场景全量重算 | 🔴 高 | 走 MLX Swift 路线；或回退 Qwen3 稠密；跟踪 issue |
| 2 | **rime-ice 词库 GPL-3.0**，闭源商用侵权 | 🔴 高 | 立项即定词库来源：自建 / 商业授权 / permissive 词库 |
| 3 | Qwen3.5 词表 248320，0.8B 中 embedding 占 ~32% 参数 | 🟡 中 | 量化 embedding；或对比 Qwen3-0.6B（词表 151936）实测择优 |
| 4 | Mac 本地微调 GDN 慢 4.2×（无 backward kernel） | 🟡 中 | 训练放云 GPU；本地只做小验证；或用 Qwen3 稠密训练 |
| 5 | Qwen3.5-0.8B 通用能力弱（MMLU-Pro 29.7 / IFEval 52.1） | 🟡 中 | 必须窄域微调 + 约束解码；不承诺通用问答能力 |
| 6 | 混合架构投机解码可能负优化（llama.cpp 实测慢 2.2–2.4×） | 🟡 中 | 用 MTP 自投机而非 draft-model；A/B 实测后再启用 |
| 7 | mlx-swift-lm 3.x 破坏性变更，旧教程失效 | 🟢 低 | 锁 `.upToNextMinor(from: "3.32.3")`，以官方 README 为准 |
| 8 | mlx-audio-swift 为第三方（Neywa-Labs），非 Apple 官方 | 🟢 低 | 锁定版本 + vendor 源码；必要时自行维护 fork |
| 9 | 输入法进程常驻内存被用户感知 | 🟡 中 | 0.8B 常驻（~0.63GB），2B 按需加载并可卸载；提供「轻量模式」 |
| 10 | Qwen3.5 全系带 vision encoder，白占体积 | 🟢 低 | 只加载 text 部分，剥离 mmproj |

---

## 7. 下一步验证清单（需要实机跑分，本文未覆盖）

- [ ] 在 **M1 8GB（最低配基线）** 上实测 Qwen3.5-0.8B-4bit 的首 token 延迟与常驻内存
- [ ] 对比 Qwen3.5-0.8B vs Qwen3-0.6B：同 prompt 下的延迟 / 内存 / 中文补全质量
- [ ] 验证 mlx-swift-lm 在**逐键增量追加**场景下的缓存复用是否真的生效（对照 llama.cpp 的坑）
- [ ] MTP 投机解码开/关的 A/B 延迟对比
- [ ] Qwen3-ASR-0.6B-4bit 流式端到端延迟（说话→出字）与中文实测 WER
- [ ] 「流式临时字幕 + 离线定稿」双跑策略的 CPU/功耗开销
- [ ] 确认词库法务方案并落地
- [ ] 输入法进程（IMEKit）与 XPC 辅助进程的内存/权限边界验证

---

## 附录：关键链接

**模型**
- Qwen3.5-0.8B：https://huggingface.co/Qwen/Qwen3.5-0.8B
- Qwen3.5-2B：https://huggingface.co/Qwen/Qwen3.5-2B
- Qwen3.5-4B：https://huggingface.co/Qwen/Qwen3.5-4B
- Qwen3.5-0.8B-Base：https://huggingface.co/Qwen/Qwen3.5-0.8B-Base
- MLX 4bit：https://huggingface.co/mlx-community/Qwen3.5-0.8B-4bit
- 官方 GGUF：https://huggingface.co/ggml-org/Qwen3.5-0.8B-GGUF
- Unsloth GGUF：https://huggingface.co/unsloth/Qwen3.5-2B-GGUF
- Qwen3-ASR-0.6B：https://huggingface.co/Qwen/Qwen3-ASR-0.6B
- Qwen3-ASR MLX：https://huggingface.co/mlx-community/Qwen3-ASR-0.6B-4bit
- Parakeet v3 MLX：https://huggingface.co/mlx-community/parakeet-tdt-0.6b-v3
- Qwen3.5 官方博客：https://qwen.ai/blog?id=qwen3.5

**引擎 / 库**
- mlx-swift-lm：https://github.com/ml-explore/mlx-swift-lm
- mlx-swift：https://github.com/ml-explore/mlx-swift
- mlx-lm：https://github.com/ml-explore/mlx-lm
- mlx-audio-swift：https://github.com/Neywa-Labs/mlx-audio-swift
- llama.cpp：https://github.com/ggml-org/llama.cpp
- whisper.cpp：https://github.com/ggml-org/whisper.cpp
- Qwen3-ASR 官方工具：https://github.com/QwenLM/Qwen3-ASR
- SenseVoice：https://github.com/QwenAudio/SenseVoice
- librime：https://github.com/rime/librime
- rime-ice（GPL-3.0，慎用）：https://github.com/iDvel/rime-ice

**关键 issue（风险依据）**
- llama.cpp KV cache 复用禁用：https://github.com/ggml-org/llama.cpp/issues/32316
- mlx-lm GDN backward kernel：https://github.com/ml-explore/mlx-lm/issues/2050

**云端 API 文档**
- 阿里百炼 OpenAI 兼容：https://help.aliyun.com/zh/model-studio/compatibility-of-openai-with-dashscope
- MiniMax：https://platform.minimaxi.com/document
- DeepSeek：https://api-docs.deepseek.com/

---

*本文档由实测 API 数据 + 官方模型卡 + 源码核实构成。延迟类结论中标注「需实机 benchmark」的部分尚未在硬件上验证，请勿直接作为性能承诺。*
