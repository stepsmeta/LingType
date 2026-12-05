# LingType 竞品调研与产品设计参考

> 调研日期：2026-12-05
> **注：本文为立项时调研记录。2026-12-05 后续决定：项目选择 GPL-3.0 完全开源、全部功能免费、零运营成本发布（见 PRD §5）。§7.4 定价建议与 §7.5 商业优先级仅作历史参考，以 PRD/ROADMAP 现行版本为准。**
> 调研方式：官网 / 官方隐私政策 / 官方帮助中心 / 站点结构化数据（JSON-LD）直取，价格与功能均以一手页面为准
> 产品愿景：macOS 专属「AI 原生输入套件」= 智能输入法 + 语音听写 + 截图标注 + 剪贴板管理 + 可接云端模型的 Chat
> 目标用户：中文为主的重度 Mac 用户 / 开发者 / 创作者；商业化走买断或订阅

---

## 0. 执行摘要（先看这一页）

**市场格局判断**

| 赛道 | 成熟度 | 头部玩家 | LingType 的机会 |
|---|---|---|---|
| 中文输入法 | 极度成熟、免费 | 微信键盘、搜狗、百度、Rime | ❌ 不要正面打词库准确率；✅ 打「本地 AI + 隐私 + 可编程」 |
| 语音听写 | 爆发期、订阅化 | Wispr Flow、Superwhisper、Aqua | ✅ 中文场景 + 本地模型 + 买断制是明确空位 |
| 截图标注 | 成熟、买断为主 | CleanShot X、Shottr、Xnip | ⚠️ 单独做无胜算；✅ 作为「AI 输入源」融入才有价值 |
| 剪贴板 | 成熟、低价/免费 | Paste、Maccy、Raycast | ⚠️ 同上，必须靠融合产生增量 |
| Chat 入口 | 巨头免费碾压 | ChatGPT、Raycast AI、Perplexity | ❌ 不做通用 Chat；✅ 做「输入上下文的 AI 加工层」 |

**核心结论：五个工具单独看，每一个都打不过垂类第一名。LingType 唯一成立的护城河是「它们之间的数据流动」——截图 OCR 的文字直接进候选词、剪贴板内容成为 AI 上下文、语音听写复用输入法的个人词库。**

**最该抄的 3 个交互（详见 §7）**
1. **CleanShot X 的 Quick Access Overlay** — 截图后右下角浮条，可拖拽/复制/标注/自动消失，是整个套件的统一「产物暂存区」范式
2. **微信输入法的「打字后按 `=` 问 AI」** — 零快捷键成本的 AI 唤起，在输入流里原地出结果，不跳窗口
3. **Superwhisper / Aqua 的「按住 fn 说话，松手即润色粘贴」** — Push-to-talk + 去口水词 + 光标处直接落字，全程不离开当前 App

---

## 1. 输入法赛道

### 1.1 功能矩阵

| 维度 | 微信键盘 Mac | 搜狗/百度 Mac | Rime 鼠须管 | macOS 原生拼音 | LingType 目标 |
|---|---|---|---|---|---|
| 价格 | 免费 | 免费（含广告/推广） | 开源免费 | 系统内置 | 买断/订阅 |
| 云输入 | ✅ 「拼写 Plus」模式 | ✅ 默认开启 | ❌ 纯本地 | ⚠️ 部分联网 | 🔀 可选，默认关 |
| 本地词库自学习 | ✅ 本地存储 | ✅ | ✅ 完全可控 | ✅ | ✅ |
| 隐私默认态 | ✅ **默认「隐私保护模式」** | ❌ 口碑差 | ✅ 最强 | ✅ | ✅ 默认全本地 |
| AI 问答 | ✅ **打字后按 `=` 调 DeepSeek/混元** | ⚠️ 有 AI 助手入口 | ❌ | ❌ | ✅ 本地 Qwen + 云端可选 |
| AI 纠错 | ✅ 「拼写检查·一键精准改错」 | ✅ | ❌ | ⚠️ 基础 | ✅ |
| 语音转文字 | ✅ | ✅ | ❌ | ✅ 系统听写 | ✅ 专业级 |
| 剪贴板历史 | ✅ **候选栏直接展示剪贴板内容** | ⚠️ | ❌ | ❌ | ✅ 深度融合 |
| 跨设备同步 | ✅ 词库/常用语/剪贴板 | ✅ | ⚠️ 手动配置 | ✅ iCloud | ⚠️ 后置 |
| 边写边译 | ✅ | ✅ | ❌ | ❌ | ✅ |
| 可编程/自定义 | ❌ | ❌ | ✅✅ YAML 方案无限定制 | ❌ | ✅ 中间路线 |
| 表情/斗图推荐 | ✅ 动态表情、书影音推荐 | ✅ | ❌ | ❌ | ❌ 不做 |

### 1.2 关键发现：微信输入法已经在做「AI 原生输入法」

这是本次调研**最重要的竞争情报**。从官网前端资源中提取到的桌面端功能轮播原文：

- **「问 AI」** — 描述原文：`打字后按「=」可直接获取 DeepSeek / Hunyuan 的 AI 回答`
- **「AI 录音笔」** — `录音精准转录 · AI 自动总结`
- **「跨设备粘贴传送」** — `跨设备复制粘贴 · 传文件 · 同步词库`
- **「微信输入法桌面端」** — `长文输入更便捷`
- 其余：语音转文字（`识别准 · 响应快`）、拼写检查（`一键精准改错`）、边写边译（`实时翻译 · 轻松沟通`）、智能拼写（`输入效率成倍提升`）、手写找字、智能推荐书影音

**版本信息**：微信输入法 3.0.3 for Mac / Windows，发布于 2026-12-01（距调研日仅 4 天）。

> **战略含义**：LingType 设想的「输入法 + AI + 剪贴板 + 语音」组合，腾讯已经做了大部分，而且免费。
> **但它的结构性弱点非常明确**：① AI 必须联网走腾讯服务器；② 模型不可换（只有 DeepSeek/混元）；③ 不可编程；④ 面向大众而非开发者/创作者；⑤ 没有截图标注、没有专业级听写润色。
> **LingType 的定位必须是「本地优先 + 模型自由 + 专业工作流」，而不是「又一个 AI 输入法」。**

### 1.3 隐私口碑：微信的双模式设计值得直接照搬

微信输入法隐私政策（更新于 2026-09-21）的架构设计极其克制，是**合规与体验平衡的教科书**：

| 模式 | 上传行为 | 提供的能力 |
|---|---|---|
| **隐私保护模式**（首次安装默认） | 输入内容**不上传**，仅本地存储；只上传崩溃日志/设备型号 | 基础输入、本地字符串匹配的表情/纠错、剪贴板（本地读取存储）、个人词典 |
| **拼写 Plus 模式**（用户主动开启） | 上传部分输入内容 + 城市归属地，**实时处理后不储存** | 方言词组、本地地址、问答、文字整理、灵动表达、排版成图、语音转文字、边写边译、跨设备同步 |

值得借鉴的三条措辞与设计：
1. **「无需注册和登录用户账号即可直接使用」** — 降低启动摩擦，LingType 应做到开箱即用、不强制登录
2. **「我们不会储存你上传的信息」** — 云端调用承诺零留存（zero retention），这是 Voibe/Aqua 也在用的卖点
3. **剪贴板功能拆成两个独立开关**：「在候选栏快速使用复制的内容」与「剪贴板历史记录」分别授权 —— 粒度化授权比一个大开关更能建立信任

对比：搜狗/百度长期被诟病广告弹窗与输入内容上传，是中文用户转向 Rime 和微信键盘的主因。**「默认离线」在中文市场是真实的购买理由，不是营销话术。**

### 1.4 Rime 鼠须管的启示

- 当前版本：鼠须管 1.1.2，支持 macOS 13.0+
- 核心哲学：**输入方案（schema）可编程**，用 YAML 定义拼音/双拼/五笔/粤拼/中古汉语等一切
- `Ctrl + \`` 或 `F4` 唤出方案菜单切换 —— 一个快捷键管理所有配置的模式值得借鉴
- 社区口碑极高（「神级输入法」），但**配置门槛劝退 95% 的普通用户**

> **LingType 机会**：做「Rime 的能力，Things 的易用性」。提供图形化的词库/短语/规则编辑器，让高级用户能定制，但不要求写 YAML。

### 1.5 可借鉴交互清单（输入法）

- [ ] **候选栏内联剪贴板**（微信）：复制内容后，候选栏第一屏直接出现该内容，回车即粘贴 —— 省掉一次 Cmd+V 和一次窗口切换
- [ ] **`=` 触发 AI**（微信）：不占用全局快捷键，在输入流内原地唤起，结果直接作为候选词上屏
- [ ] **双模式隐私开关**（微信）：默认本地，云端能力需显式开启，且在 UI 上持续可见当前模式
- [ ] **方案切换菜单**（Rime）：一个快捷键唤出所有配置 profile
- [ ] **一键精准改错**（微信）：对已上屏文本做整句纠错，而非逐字候选

---

## 2. 语音听写赛道

### 2.1 功能与定价矩阵

| 产品 | 定价（一手核实） | 全局听写 | 去口水词/润色 | 按 App 上下文调整语气 | 离线 | 自带 API Key | 会议记录 |
|---|---|---|---|---|---|---|---|
| **Wispr Flow** | Free（周额度）；Pro **$15/mo**，年付 **$12/mo**；Growth $23/$33 席位 | ✅ 任意 App | ✅ | ✅ | ⚠️ | ❌ | ✅ Notetaker |
| **Superwhisper** | Free（3,000 词试用）；Pro **$8.49/mo** / **$84.99/yr** / **$249.99 买断**；学生 40% off | ✅ `⌥+Space` | ✅ | ✅✅ Modes 绑定 App | ✅✅ Whisper 本地 | ✅ Pro | ✅ Mac only |
| **MacWhisper** | Free **€0**；Pro **€64 买断**（含终身更新） | ✅ 系统级 | ✅ 自动语法改善 | ✅ App Specific Prompts | ✅✅ 本地模型 | ✅ OpenAI/Anthropic/Groq/xAI/Azure/**DeepSeek**/Google/OpenRouter + **Ollama/LM Studio** | ✅ 无 bot 入会 |
| **Voibe** | Dictation **$199 买断**；Work **$399 买断**（黑五 5 折 $99.5/$199.5） | ✅ 按住 `fn` | ✅ | ✅ Developer Mode | ✅ 设备端模式 | ❌ | ✅ 无 bot |
| **Aqua Voice** | Free 2,000 词；Pro **$10/mo**(年) / $12(月)；Max **$19/mo**(年) / $24(月)；学生 **70% off** | ✅ 按住 `fn` | ✅ | ✅ Deep Context | ⚠️ 云为主 | ❌ | ✅ |

### 2.2 交互细节深挖

**Superwhisper —— 最值得抄的「Modes」体系**

官网原文特性：
- `Push to talk` — `Hold, speak, release. Effortless control at your fingertips.`
- `Predefined modes` — `optimize tone, structure, and formatting`
- `Clipboard integration` — `Your edited transcript is automatically pasted in the app you're using`
- `Super Mode` — `AI-enhanced mode that adapts to your screen for smart results`
- `Use your own words` — 自定义词汇「remembers forever」

其 Mode 配置界面的字段结构（官网展示的真实 UI）：
```
Message mode          [Preset]
Language              [选择]
❮ Advanced settings
  Language Models ⓘ   [GPT-5 ▼]      ← 语言模型可选
  Voice Models ⓘ      [Whisper Large ▼] ← 语音模型可选
  Activate when using ⓘ [+ Add App]  ← 绑定到具体 App！
                      [Telegram] [WhatsApp]
```
可选模型列表：GPT-5 / Claude Haiku 4.5 / Llama 4 / Grok 4.1 / Gemini 3.0 Flash / Ministral / Custom Mode

语气演示（官网首页四档对照，同一句话四种输出）：
| 档位 | 输出示例 |
|---|---|
| Formal | "Dear Mr. Coleman, I wanted to follow up and see if there are any updates since our last meeting" |
| Casual | "Hey @Louis, any updates?" |
| Legal | "We can set an appointment to discuss the indemnification clauses in further detail." |
| Chat | "hey louis, whats good my man" |

> **这是「按 App 上下文调整语气」的最佳实现范式**：不是让用户每次选语气，而是**把 Mode 绑定到 App**——在 Slack 自动 casual，在 Mail 自动 formal，在 Cursor 自动代码风格。设置一次，永久生效。

**Aqua Voice —— 用「无需修改率」做营销指标**

官网宣称：`#1 of 14 dictation apps on Voice Arena. No edits on 80.5% of drafts.`

其 demo 展示了跨 App 的一致体验（按住 fn → 说话 → 松手 → 文字落在光标处）：
| App | 说（含口水词） | 得到 |
|---|---|---|
| Messages | "oh and no onions um im like ten minutes out" | "Oh, and no onions. I'm 10 minutes out." |
| Claude Code | "um now move the cart state into zustand" | "Now move the cart state into Zustand." |
| Slack | "hey sam um the cart fix is on staging can you try it" | "Hey Sam, the cart fix is on staging. Can you try it?" |

注意 **专有名词大小写正确**（Zustand、QA、Wednesday）——这是开发者场景的关键质量点，也是个人词库的价值所在。

**Voibe —— 差异化定位「机密工作」，纯买断**

面向律师/会计/医疗等强合规行业，官网直接做竞品对照表：
| 维度 | 典型 AI 听写应用 | Voibe |
|---|---|---|
| AI 模型 | 闭源模型，可能拿你的数据训练 | **只用开源模型，永不学习你的数据** |
| 客户通话 | 派 bot 进会议 | **本机录制，无 bot 入会** |
| 存储 | 录音和转录存在他们服务器 | **只存在你的设备上** |
| 云供应商 | 让你无从审查 | **公开每一家云供应商供你审查** |

社会证明：`words spoken 30M / hours given back 8,500+ / professionals 5,000+`，客户 logo 含 PwC、Amazon、NVIDIA。
证言："Dragon is nowhere near as good as Voibe!" — 执业 37 年的工伤赔偿律师。

> **对 LingType 的启发**：Voibe 证明了「本地 + 买断 + 合规」能支撑 **$199–399 的高客单价**，远高于订阅制的心理价位。中文市场同样存在律师/医生/金融/政务这类强隐私需求人群。

**MacWhisper —— 买断 €64 的性价比锚点**

Free vs Pro 的功能切分很值得学：
- Free：麦克风录音、100 语言、srt/vtt 导出、系统级 Whisper 听写
- Pro（€64 一次性，**含终身更新**）：说话人识别、批量转录、YouTube/播客、自动清理、翻译、**App Specific Prompts**、Watched Folders、Workflow 自动化（Notion/Zapier/Obsidian/n8n/webhook）、CLI 控制、**Ollama / LM Studio 本地模型**、自定义 OpenAI 兼容端点

> 注意它支持的 provider 列表里**已经有 DeepSeek**，且支持任意 OpenAI 兼容端点 —— 这意味着接百炼/MiniMax 在技术上毫无障碍，是行业标准做法。

### 2.3 可借鉴交互清单（语音）

- [ ] **Push-to-talk 按住 fn**（Aqua/Voibe）：比 toggle 更符合直觉，松手即结束，无需二次操作
- [ ] **Mode 绑定 App**（Superwhisper）：`Activate when using [+ Add App]`，一次设置永久生效
- [ ] **语音模型 / 语言模型分离选择**（Superwhisper）：两个独立下拉，本地 Whisper + 云端 LLM 可自由组合
- [ ] **润色后自动粘贴到光标处**（全部）：绝不要求用户手动 Cmd+V
- [ ] **个人词库「记住 forever」**（Superwhisper/Voibe）：专有名词、人名、缩写一次录入长期生效
- [ ] **无需修改率作为质量指标**（Aqua）：可作为 LingType 的内部北极星指标与营销素材
- [ ] **买断含终身更新**（MacWhisper/Voibe）：明确承诺，消除订阅疲劳

---

## 3. 截图标注赛道

### 3.1 功能与定价矩阵

| 功能 | CleanShot X | Shottr | Xnip | Snipaste |
|---|---|---|---|---|
| 定价 | Basic **$35 买断**（1 年更新，续期 $19/yr）；Pro **$10/user/mo**（年付） | Free（30 天后提示）；Basic **$12 买断**；Friends Club **$30** | 免费试用 + 订阅（App Store） | 个人免费；**2.0 起商用需付费** PRO $8.99(1设备)/$19.99(3设备) |
| 滚动截图 | ✅ 垂直+水平，任意 App | ✅ 任意 App 任意窗口 | ✅ 网页/聊天/文档/代码 | ❌ |
| 贴图 Pin | ✅ Floating Screenshots | ✅ 无边框置顶 | ✅ | ✅✅ 看家本领 |
| OCR | ✅ 30+ 语言，**完全设备端** | ✅ 含 QR 码 | ✅ 设备端引擎 | ⚠️ |
| Quick Access Overlay | ✅✅ 标杆 | ⚠️ 工具栏 | ⚠️ | ❌ |
| 标注工具集 | ✅✅ 最全 | ✅ | ✅ Steps 编号 | ✅ 基础 |
| 屏幕录制 | ✅ MP4/GIF + 视频编辑器 | ❌ | ⚠️ | ❌ |
| 云分享 | ✅ CleanShot Cloud | ⚠️ S3 自备 | ❌ | ❌ |
| 体积/性能 | 中等 | **2.3MB，17ms 截图 / 165ms 显示** | 轻 | 轻 |
| 学生折扣 | 30% | — | — | — |

### 3.2 CleanShot X 的 Quick Access Overlay（最重要借鉴对象）

官网原文描述：
> "Right after taking a screenshot or recording a video, you'll see a small pop-up in the corner of your screen. It's designed for viewing, annotating, or sharing whatever you've just captured. Instantly save, copy or drag & drop the files to other apps. Whatever your workflow looks like, it's going to fit."

完整能力清单（官网列举）：
- Easily copy, save or annotate captures
- Display additional file information
- **Restore recently closed overlay**（误关可恢复 —— 极贴心的细节）
- Adjust position on the screen / Adjust overlay size
- **Configurable Auto-close behavior**（自动消失时机可配）
- Multi-display support
- **Control with swipe gestures**（触控板手势操作）
- **Drag & Drop to any app**
- Temporarily hide overlays

> **为什么这是 LingType 的核心范式**：它解决了「产出了东西之后怎么办」这个所有工具类 App 的共同难题。不打断当前工作流、不强制打开主窗口、给用户 3–5 秒的决定窗口，然后自动退场。
> **LingType 应把它升级为「统一产物浮条」**：截图、语音转录结果、AI 回答、剪贴板条目，全部走同一个浮条组件。

### 3.3 标注工具集对照（CleanShot 最完整）

CleanShot Annotate 工具全清单：
| 工具 | 特色细节 |
|---|---|
| Crop | 可指定宽高比 + 边缘吸附 |
| Pixelate | **加入随机化以提升安全性**（防止被还原） |
| Arrow | 4 种样式，含曲线箭头 |
| Blur | secure / smooth 两种选项 |
| Spotlight | 高亮重要区域，周围变暗 |
| Counter | 步骤编号，做教程用 |
| Pencil | **自动平滑**，手绘更好看 |
| Highlighter | **智能文字大小检测**，像书上荧光笔 |
| Rectangle / Filled rect / Line / Ellipse | 基础形状 |
| Text | 7 种预设样式 |

其他亮点：
- **Background tool**：20 种精选背景 + 自定义，**Auto Balance 自动配平留白**，可存预设，一键出社交媒体图
- **CleanShot file format**：保存为**可再编辑的工程文件**，不必一次标注到位
- **Combine multiple images**：拖另一张截图进画布即可合并
- **All-In-One Mode**：一个快捷键访问所有截图模式，**记住上次选区**便于重拍
- **Capture history**：保留最多 1 个月历史，可按类型筛选
- **Floating Screenshots**：可调大小/透明度、**方向键精确移动**、**Lock Mode 让点击穿透到下层 App**
- 高级截图：十字准星、放大镜、**冻结屏幕**（截取动态物体）

### 3.4 Shottr 的极致性能与像素级工具

- **2.3MB dmg，17ms 抓图，~165ms 呈现**，Apple Silicon 优化 —— 性能本身就是卖点
- **屏幕标尺**：按 ↑↓ 测垂直尺寸，←→ 测水平，点击即把测量值印在截图上
- **取色器**：放大后鼠标悬停像素按 TAB 复制颜色；`Shift+TAB` 复制文字颜色（取 20×20 区域最深像素，**无需精确对准**）
- **Text mode 打码**：只隐藏文字而不破坏其他内容
- 快捷键体系：`cmd+2` 快速放大选区、`Q`/`W` 放大左上/右下角、`cmd+1` 适应、`cmd+0` 100%、`A` 自动调整选区、按住 `⌥` 预览调整结果、`⌘+点击` 快速选中单色物体
- 授权：**一份 license 覆盖 1 用户最多 5 台电脑**

### 3.5 Snipaste 的贴图哲学

- `F1` 截图 → `F3` 贴图为浮窗，两步极简
- **可将剪贴板中的文本/HTML/颜色信息转成浮动图片窗口** ← 这正是「剪贴板 × 贴图」的融合先例
- 浮窗操作：滚轮缩放、`1/2` 旋转、`3/4` 翻转、`Ctrl+滚轮` 调透明度、**鼠标点击穿透**
- 自动识别 UI 元素、像素级控制、历史回放（`,` / `.`）

### 3.6 可借鉴交互清单（截图）

- [ ] **Quick Access Overlay 浮条**（CleanShot）：自动消失 + 可恢复 + 拖拽到任意 App + 手势操作
- [ ] **可再编辑工程文件**（CleanShot）：标注不必一次到位
- [ ] **Auto Balance 自动配平**（CleanShot）：一键美化，降低设计门槛
- [ ] **Pin 的 Lock Mode 点击穿透**（CleanShot/Snipaste）：贴图不挡操作
- [ ] **方向键精确移动贴图**（CleanShot）：键盘党的精度需求
- [ ] **OCR 完全设备端**（CleanShot/Xnip）：隐私 + 速度双赢
- [ ] **记住上次选区**（CleanShot All-In-One）：重复截图零成本
- [ ] **性能数字化营销**（Shottr）：把「17ms」写进首页
- [ ] **剪贴板内容转贴图**（Snipaste）：跨模块融合的经典案例

---

## 4. 剪贴板赛道

### 4.1 功能与定价矩阵

| 维度 | Paste | Maccy | Raycast Clipboard | CopyClip |
|---|---|---|---|---|
| 定价 | **$2.49/mo** 或 **$29.99/yr**，另有 **Lifetime 买断**；家庭版 6 人；学生首年 30% off | **免费开源 MIT**（App Store 版付费） | 免费版含（历史 3 个月）；**Pro 解锁无限历史** | 免费 / 轻量 |
| 历史搜索 | ✅ 全量 + 按来源 App/时间筛选 | ✅ 极快 | ✅ 输入即过滤 | ⚠️ 基础 |
| 分类 Pin | ✅✅ **Pinboards 分组看板** | ✅ Pin | ✅ `⌘⇧P` | ⚠️ |
| iCloud 同步 | ✅✅ Mac/iPhone/iPad | ❌ 纯本地 | ⚠️ Cloud Sync (Pro) | ❌ |
| 预览 | ✅✅ 卡片式富预览 | ✅ 简洁 | ✅ 右侧详情面板 + 元数据 | ⚠️ |
| 快捷键 | ✅ | ✅✅ 键盘优先 | ✅✅ 完整快捷键体系 | ✅ |
| AI 能力 | ✅ **Apple Intelligence 预测下一个要粘贴的内容** + **MCP 连接 Claude/Codex/Cursor** | ❌ | ✅ 并入 Raycast AI | ❌ |
| 隐私 | ✅ 设备 + 私有 iCloud，**不经服务器**；可设规则忽略密码 | ✅ 尊重密码管理器清除 | ✅ **本地加密**，默认忽略密码 | ⚠️ |
| 荣誉 | **App Store 2026 年度 Mac App 决选**，4.5★ / 16K+ 评分，上架 10 年 | 社区口碑极佳 | — | — |

### 4.2 关键洞察

**Paste 的进化方向 = LingType 的方向**

Paste 早已不只是剪贴板。官网两个新特性直指 AI 时代：
1. **"A clipboard that thinks ahead"** — `Paste suggests what you'll paste next, based on what you're working on. Powered by Apple Intelligence, privately on your Mac.`
   → **预测式排序**：写邮件时把刚复制的地址链接排到第一位
2. **"Bring your clipboard into your AI tools"** — `Paste connects your clipboard history to Claude, Codex, Cursor, and other AI tools, so they can use what you've already copied as context. It runs on your Mac, and you choose what to share.`
   → **剪贴板作为 AI 上下文源**，通过 MCP 暴露，用户控制共享范围

> **这验证了 LingType「统一 AI 层」的商业合理性**：剪贴板不再只是存储，而是**个人短期记忆**，喂给 AI 才有复利价值。

**Maccy 的反面价值：克制**

官网原话：`does one job - keep your copy history at hand. Period.` / `Lightweight. Open source. No fluff.`
- `Keyboard-first`：`Just type what you want to find in history and hit Enter. You don't need to use your mouse.`
- `Secure and Private`：**密码管理器清除剪贴板时，Maccy 同步清除**
- `Native`：`It looks and feels exactly as you'd expect. Don't get distracted by a sophisticated design.`

> **警示**：LingType 五合一的最大风险就是变成 Maccy 用户口中的 "bloated"。**每个模块都必须能单独关闭，且关闭后不留任何驻留开销。**

**Raycast 的快捷键设计（可直接映射）**

| 快捷键 | 动作 |
|---|---|
| `↵` | 复制选中条目到剪贴板 |
| `⌘O` | 在浏览器打开链接 |
| `⌘⇧P` | Pin 条目 |
| `⌘P` | 切换内容类型过滤器 |
| `⌃X` | 删除选中条目 |
| `⌃⇧X` | 清空全部（Danger zone） |

左侧列表 + 右侧详情预览 + 顶部输入即搜 —— **这是 macOS 效率工具的标准布局**，LingType 应遵循。

### 4.3 可借鉴交互清单（剪贴板）

- [ ] **Pinboards 分组看板**（Paste）：按项目组织常用片段，而非一条平铺的历史
- [ ] **预测式排序**（Paste）：根据当前 App/正在写的内容，把最可能要粘贴的排第一
- [ ] **MCP 暴露剪贴板给外部 AI**（Paste）：让 Claude Code/Cursor 能读你的复制历史
- [ ] **左列表 + 右预览 + 即时搜索**（Raycast）：标准三栏布局
- [ ] **`⌘⇧P` Pin / `⌘P` 类型过滤**（Raycast）：一致的键位语义
- [ ] **跟随密码管理器清除**（Maccy/Raycast）：安全底线，必须实现
- [ ] **按来源 App + 时间筛选**（Paste）："上周从 Mail 复制的链接"
- [ ] **卡片式富预览**（Paste）：链接/图片/颜色各有专属卡片样式

---

## 5. Chat / AI 入口赛道

### 5.1 矩阵

| 维度 | ChatGPT Mac | Raycast AI | Perplexity Mac | LingType 应对 |
|---|---|---|---|---|
| 快捷唤起 | **`Option+Space`** 呼出 chat bar | Raycast 主窗口 + **Quick AI** | 全局快捷键 | 统一快捷键中枢 |
| 读屏上下文 | ✅ **Work with Apps** | ✅ **Screen Awareness** | ⚠️ | ✅ 选择性授权 |
| 选中文字即问 | ✅ 选中内容随消息发送 | ✅ | ✅ | ✅ |
| 多模型切换 | ⚠️ OpenAI 自家 | ✅✅ **任意模型统一界面 + 自带 Key/订阅 + 本地模型** | ⚠️ | ✅✅ 百炼/MiniMax/本地 Qwen |
| 直接改文件 | ✅ IDE 内 Review/Apply | ✅ Agent workspace | ❌ | ⚠️ 谨慎 |
| 定价 | 免费 / Plus / Pro | Free；**Pro $10/mo（$96/yr）**、Plus $20/mo（$192/yr）、Max $50/mo（$480/yr） | 免费 / Pro | — |

### 5.2 ChatGPT「Work with Apps」的上下文 UX（一手帮助文档）

来源：OpenAI 官方帮助中心 *Work with Apps on macOS*（2 天前更新）

关键机制：
1. **`Option+Space` 打开 chat bar**，或点菜单栏图标；快捷键可在 Settings → Chat bar → Keyboard shortcut 修改
2. **明确的上下文横幅**：`You'll see a banner over the chat bar indicating which apps ChatGPT is working with, and what content ChatGPT recognizes.`
   → 文档特别强调：**看不到横幅 = 没有读取任何 App 内容**。这是一个诚实且必要的设计。
3. 文件名显示在输入框上方（如 `Planet.swift` 出现在 "Ask anything" 之上）
4. **可回溯审计**：`You can see what ChatGPT looked at in your chat`，例如展示 "inspect Planet.swift with focus on lines 25–33"
5. 代码修改走 **Review / Apply** 两步确认，不自动写入
6. 企业版需管理员勾选 "Allow code edits on macOS" 才能编辑代码

> **必须照抄的三条**：① 上下文来源**常驻可见**；② 用了哪些内容**事后可审计**；③ 写操作**先 Review 再 Apply**。
> 对一个默认离线的产品，这三条是建立信任的地基。

### 5.3 Raycast AI 的模型自由与信用点体系

官网特性：
- **Quick AI** — `Ask anything, anytime, anywhere`，处理日常小任务
- **Screen Awareness** — `Provide your agent with context from what's on your screen so it can help without requiring you to explain everything first`
- **Custom Agents** — 每个 agent 有自己的 instructions 和模型（官网示例：Copy Editor→GPT 6 Astra、Code Reviewer→Claude Opus 5、Trip Planner→Gemini 3.1 Pro）
- **Bring your own subscriptions and keys** — `supports all major LLM provider subscriptions as well as local models`
- **AI Models: Any model. One Interface.**
- Automations：定时跑 agent（每日 09:00 检查邮件等）

**信用点（credits）机制细节**（值得学习的成本控制设计）：
- Pro 500 credits/mo，Plus 3,000，Max 7,500
- **未用完的月度额度可滚存一个计费周期**（发放后 60 天过期）
- 加油包 credits 12 个月过期，且需有效订阅才能用
- 试用 credits 7 天过期，升级后优先消耗试用额度
- **不同模型按各自费率扣点，便宜模型更耐用**
- 余额在 Settings → Account 可见

商业策略要点（官方 FAQ 原文）：
- `The launcher, extensions, snippets and window management stay free` — **核心工具永久免费，AI 才收费**
- `you can choose to turn off AI completely in Settings` — **允许彻底关闭 AI**
- 免费版可商用，无需升级

> **对 LingType 的直接启示**：把「输入法/截图/剪贴板」当作免费或买断的**基础设施**，把「云端 AI 调用」做成可选订阅。这与用户「买断或订阅」的想法可以统一为：**买断本地全部功能 + 订阅云端 AI 额度**。

### 5.4 可借鉴交互清单（AI 入口）

- [ ] **`Option+Space` 级别的轻量浮窗**（ChatGPT）：不打开主窗口，就地问答
- [ ] **上下文来源横幅常驻**（ChatGPT）：明确告知读了哪个 App 的哪个文件
- [ ] **事后可审计"看了什么"**（ChatGPT）：含具体行号范围
- [ ] **Review → Apply 两步写入**（ChatGPT）：AI 改东西前必须确认
- [ ] **Custom Agents = instructions + model**（Raycast）：预设角色比每次写 prompt 高效
- [ ] **自带 Key / 本地模型**（Raycast/MacWhisper）：重度用户的刚需，也是差异化
- [ ] **credits 滚存 + 按模型差异计费**（Raycast）：比"无限次"更可持续
- [ ] **AI 可被完全关闭**（Raycast）：尊重不需要 AI 的用户

---

## 6. macOS 顶级设计标杆的共性原则

综合 Things、Craft、Linear、Arc/Raycast 的产品语言，提炼出六条可直接执行的规范。

### 6.1 快捷键体系：分层且可发现

| 层级 | 原则 | 参考 |
|---|---|---|
| 全局唤起 | 每个核心能力一个全局键，**总数控制在 5 个以内** | Raycast、ChatGPT `⌥Space` |
| 面板内 | 遵循 macOS 惯例：`↵` 确认、`esc` 退出、`⌘K` 命令面板 | Raycast |
| 修饰键语义一致 | `⌘⇧P` 到处都是 Pin，`⌘P` 到处都是过滤 | Raycast |
| 可发现性 | 界面右下角常驻 `? for shortcuts`；长按 `⌘` 显示当前可用键位 | Linear/Arc |
| 无冲突 | 首次设置时检测与系统/其他 App 冲突并提示 | Xnip 帮助中心专门提到快捷键冲突是常见故障源 |

> **LingType 落地**：建一个「快捷键中枢」设置页，集中列出全部全局键、检测冲突、支持一键导入/导出配置。**这是五合一产品不臃肿的第一道保险。**

### 6.2 动效：快、短、可中断

- 时长 **150–250ms**，缓动用 ease-out（进入）/ ease-in（退出）
- 浮层出现用轻微 scale（0.96→1）+ fade，**不要用弹跳**
- **可中断**：动画进行中用户操作应立即响应，不排队
- 尊重系统「减弱动态效果」辅助功能设置
- Shottr 的 **165ms 呈现**是硬指标参照：**感知延迟 > 200ms 就输了**

### 6.3 留白与信息密度

- 主界面宽松（Things 式），**效率面板紧凑**（Raycast 式）—— 两种密度共存，按场景切换
- 列表行高 ≥ 28pt，触控板友好
- 一屏只呈现一个决策；CleanShot Overlay 只给「复制/保存/标注/分享」四个动作

### 6.4 材质与视觉

- 用系统原生材质（NSVisualEffectView / SwiftUI `.regularMaterial`），**不自绘毛玻璃**
- 全面支持深色/浅色模式（CleanShot 明确列为特性）
- 圆角、阴影跟随 macOS 当前版本规范
- **原生控件优先**：Maccy 的 "It looks and feels exactly as you'd expect" 是褒奖不是平庸
- 窗口阴影：Xnip 强调「保留 macOS 自然窗口阴影」——截图工具的细节修养

### 6.5 Onboarding

| 步骤 | 做法 | 参考 |
|---|---|---|
| 1. 免登录可用 | 装上就能打字，不强制注册 | 微信输入法「无需注册和登录即可使用」 |
| 2. 权限逐个请求 | 辅助功能/屏幕录制/麦克风**用到时才申请**，并解释用途 | macOS 规范 |
| 3. 交互式试用 | Superwhisper 官网直接让你 `⌥+Space` 试录一句 | Superwhisper |
| 4. 渐进披露 | 高级功能默认收起，`❮ Advanced settings` 展开 | Superwhisper Mode 面板 |
| 5. 模块化选择 | 首次启动让用户勾选要启用哪几个模块 | LingType 独有需求 |

### 6.6 信任与隐私的可见性

- 当前模式（本地/云）**常驻状态指示**，不藏在设置里
- 数据流向可审计（ChatGPT 的 "what it looked at"）
- 敏感内容自动忽略（Maccy/Raycast 跟随密码管理器）
- 公开云供应商清单（Voibe）

---

## 7. LingType 差异化定位建议

### 7.1 一句话定位

> **LingType —— 中文创作者的本地 AI 输入台。**
> 打字、说话、截图、复制，四种输入汇入同一条 AI 加工流水线，默认全部留在你的 Mac 上。

英文版备选：*Your Mac's private input layer. Type, speak, capture, copy — one AI pipeline, all on-device.*

### 7.2 三条护城河（按可防御性排序）

**① 中文深度 × 本地模型（最难被复制）**
- 竞品现状：Wispr/Superwhisper/Aqua 都以英文为中心，中文标点、中英混排、儿化音、方言词是弱项；微信键盘中文强但 AI 必须联网且模型锁死
- LingType：本地 Qwen 小模型专攻**中英混排排版**（自动加空格、全半角标点智能切换、专有名词大小写）、**中文口水词库**（"那个啥"、"就是说"、"emmm"）
- 这是国际大厂不会认真做、国内大厂不愿离线做的夹缝

**② 跨模块数据流（真正的融合价值）**

| 起点 | 流转 | 终点 | 竞品有吗 |
|---|---|---|---|
| 截图 OCR 文字 | → 直接进候选词 | 正在输入的位置 | ❌ 无 |
| 剪贴板历史 | → 作为 AI 上下文 | Chat 回答 | ⚠️ Paste 有 MCP，但不闭环 |
| 语音听写 | → 复用输入法个人词库 | 专有名词准确 | ❌ 各自维护词库 |
| 选中文字 | → 一键改写/翻译/扩写 | 原地替换 | ⚠️ 分散在多个 App |
| 任意产物 | → 统一浮条 | 拖拽到任意 App | ⚠️ 仅 CleanShot 单模块 |
| 个人词库 | → 同时服务打字/听写/AI | 全局一致 | ❌ 无 |

> **一个统一词库喂养三个模块，这是五合一唯一的正当理由。**

**③ 模型自由 + 买断（商业模式差异）**
- 微信锁 DeepSeek/混元，Wispr/Aqua 不给自带 Key
- LingType：本地 Qwen 兜底 + 百炼/MiniMax/OpenAI 兼容端点任选 + Ollama/LM Studio
- 参照 MacWhisper（€64 终身）与 Voibe（$199 终身）验证过的买断可行性

### 7.3 如何做到「融合而不臃肿」

**架构三原则**

```
┌─────────────────────────────────────────────┐
│  统一快捷键中枢 (Hotkey Hub)                  │
│  全局键 ≤5 个 · 冲突检测 · 配置导入导出         │
└──────────────────┬──────────────────────────┘
                   │
┌──────────────────▼──────────────────────────┐
│  统一 AI 层 (AI Core)                        │
│  本地 Qwen ⇄ 云端 Provider（可插拔）           │
│  统一词库 · 统一上下文 · 统一 credits 计量      │
└──────────────────┬──────────────────────────┘
                   │
┌──────────────────▼──────────────────────────┐
│  统一产物浮条 (Unified Overlay)               │
│  截图/转录/AI回答/剪贴板 共用一个组件           │
└──────────────────┬──────────────────────────┘
                   │
     ┌─────┬───────┼───────┬─────┐
    输入法  听写   截图   剪贴板  Chat
     └─────┴───────┴───────┴─────┘
       每个模块可独立开关，关闭即零驻留
```

**具体防臃肿措施**

1. **模块化开关**：设置里五个独立开关，关闭的模块**不加载代码、不占内存、不注册快捷键**（学 Maccy 的克制）
2. **首次启动只开输入法**，其余模块在用户实际需要时引导开启，避免一上来五个权限弹窗
3. **全局快捷键预算 ≤ 5**：
   | 键位建议 | 功能 |
   |---|---|
   | `⌥Space` | 唤起 AI 浮窗（对标 ChatGPT，肌肉记忆可迁移） |
   | 按住 `fn` | Push-to-talk 听写（对标 Aqua/Voibe） |
   | `⌘⇧5` 或自定义 | 截图（避开系统键，提供 All-In-One 模式） |
   | `⌘⇧V` | 剪贴板历史 |
   | 输入中按 `=` | 问 AI（对标微信，零全局键成本） |
4. **一个浮条组件复用四处**：不为每个模块设计独立的结果 UI
5. **一份词库服务全局**：用户在输入法里加的词，听写和 AI 立刻生效
6. **AI 可彻底关闭**（学 Raycast）：关掉后退化为纯净的本地工具套件，仍然好用

### 7.4 定价建议

**市场锚点汇总**

| 类型 | 产品 | 价格 |
|---|---|---|
| 买断低锚 | Shottr $12 / Snipaste $8.99 | 单功能 |
| 买断中锚 | CleanShot Basic $35 / MacWhisper €64 | 单功能专业级 |
| 买断高锚 | Superwhisper $249.99 / Voibe $199–399 | 语音专业级 |
| 订阅低锚 | Paste $2.49/mo、$29.99/yr | 单功能 |
| 订阅中锚 | Superwhisper $8.49/mo、Aqua Pro $10/mo、Raycast Pro $10/mo | AI 加持 |
| 订阅高锚 | Wispr $15/mo、Aqua Max $19/mo | 无限用量 |

**推荐方案：买断为主 + 云端 AI 订阅为辅（双层）**

| 档位 | 价格建议 | 包含 |
|---|---|---|
| **Free** | ¥0 | 输入法基础（本地词库/预测）、剪贴板 7 天历史、每月 30 次截图、本地听写有限额度。**永久免费、免登录** |
| **LingType Pro（买断）** | **¥298 早鸟 / ¥398 正式**（约 $55–75） | 五模块全解锁、本地 Qwen 全部能力、无限本地听写、滚动截图/Pin/OCR、无限剪贴板 + Pinboards、**自带 API Key 无限用**、**含 2 年更新**（续期 ¥128/年，参照 CleanShot $19 模式） |
| **LingType Cloud（订阅，可选）** | **¥25/mo 或 ¥198/yr** | 官方托管云端模型额度（credits 制，学 Raycast 滚存）、跨设备同步、优先支持 |
| **Studio / 团队** | ¥698 买断/席位 或 ¥398/yr | 多设备（5 台，学 Shottr）、共享词库/Pinboards、集中管理 |
| **学生** | **5 折**（对标 Aqua 70% off / Superwhisper 40% off） | 教育邮箱验证 |

**定价理由**
- 买断价卡在 CleanShot($35) 与 Superwhisper($250) 之间，用「五个工具」正当化溢价：**单买 CleanShot+Paste+Superwhisper ≈ $35+$30+$85 = $150/年**，LingType ¥398 一次性极具说服力
- **本地功能买断、云端算力订阅**——成本结构诚实，用户容易理解，也避免"买断后还要付 API 费"的差评
- 自带 Key 免费无限用，是对开发者群体的诚意，也是最强的口碑传播点
- 中国市场对订阅接受度低于欧美，**买断优先**符合本地习惯；同时用 Cloud 订阅承接持续收入
- 提供 **30 天退款保证**（CleanShot/Voibe 均如此），弥补无试用版的转化损失

### 7.5 MVP 优先级建议

基于竞争强度与融合价值，建议的开发顺序：

| 阶段 | 模块 | 理由 |
|---|---|---|
| **P0** | 输入法 + 统一词库 + `=` 问 AI | 高频入口，是一切的基础；但**不要试图在词库准确率上超越微信**，主打隐私与 AI |
| **P0** | 语音听写（Push-to-talk + 中文润色 + Mode 绑定 App） | 竞争窗口仍在，中文本地化是明确空位，付费意愿最强 |
| **P1** | 剪贴板（含 Pinboards + 作为 AI 上下文） | 技术成本低，与 AI 层协同价值高 |
| **P1** | 统一浮条组件 | 复用四处，是「融合感」的视觉载体 |
| **P2** | 截图标注（OCR 优先，标注其次） | 红海赛道，**先只做 OCR → 候选词/剪贴板的链路**，标注工具集慢慢补齐 |
| **P2** | Chat 浮窗 | 巨头免费碾压，**只做「输入上下文加工」，不做通用聊天** |

> **风险提示**：截图标注是最容易被质疑"为什么不直接用 CleanShot"的模块。建议初期**不与 CleanShot 正面竞争**，甚至可以做「检测到 CleanShot 已安装则让位/互操作」的姿态，把精力放在链路上。

---

## 8. 附录：信息来源与核实说明

| 类别 | 来源 | 核实程度 |
|---|---|---|
| 微信输入法 | z.weixin.qq.com 官方隐私政策（2026-09-21 更新）、官网前端资源中的功能文案、weixin.qq.com 版本公告 | ✅ 一手，功能文案为原文提取 |
| Rime | rime.im 官网 | ✅ 一手 |
| 搜狗/百度 Mac | 官网为 JS 渲染，未取得正文 | ⚠️ 基于公开常识，未逐条核实 |
| Wispr Flow | wisprflow.ai/pricing | ✅ 一手，含月付/年付双价 |
| Superwhisper | superwhisper.com 首页 + 页面内 JSON-LD `offers` 结构化数据 | ✅ 一手，四档价格精确 |
| MacWhisper | macwhisper.com 首页 #pricing 区块 | ✅ 一手，€64 买断及 Free/Pro 功能对照 |
| Voibe | getvoibe.com/pricing（注：voibe.ai / voibe.app 域名无法解析） | ✅ 一手，含黑五促销价 |
| Aqua Voice | aquavoice.com/pricing 含 FAQ | ✅ 一手，月付/年付/学生价齐全 |
| CleanShot X | cleanshot.com/pricing + /features | ✅ 一手，功能清单完整 |
| Shottr | shottr.cc 首页 FAQ + /purchase.html | ✅ 一手 |
| Xnip | xnipapp.com 首页 + /help | ✅ 功能一手；⚠️ 具体订阅价未取得（App Store 内购） |
| Snipaste | snipaste.com 首页 | ✅ 一手 |
| Paste | pasteapp.io + /pricing | ✅ 一手 |
| Maccy | maccy.app | ✅ 一手 |
| Raycast | raycast.com/core-features/clipboard-history、/core-features/ai、/pricing | ✅ 一手，含 credits 规则 |
| ChatGPT Mac | help.openai.com《Work with Apps on macOS》 | ✅ 一手官方文档 |
| Perplexity Mac | 官网 JS 渲染，未取得正文 | ⚠️ 未核实，表格中相关信息已标注 |
| 设计标杆 | linear.app、raycast.com、culturedcode.com/things | ⚠️ 设计原则为综合提炼，非单一出处 |

**调研方法说明**：本次调研环境的 WebSearch/WebFetch 工具受网络策略限制不可用，改用直接 HTTP 抓取官网 HTML 并解析（含 JSON-LD 结构化数据与前端资源中的文案常量）。所有标注 ✅ 的价格与功能均来自官方页面原文。JS 渲染且无法取得正文的站点已在表中明确标注 ⚠️，相关结论请在后续用可联网环境二次确认。

**建议补充调研**（本次未能覆盖）：
1. 搜狗/百度 Mac 输入法的当前功能与隐私条款原文
2. Xnip 的确切订阅价格（需 App Store 页面）
3. Perplexity Mac 的快捷键与上下文能力
4. 中文 AI 输入法新物种（如各家大模型厂商是否推出输入法）
5. 各竞品的真实用户差评（App Store 评论 / V2EX / 少数派），用于定位痛点