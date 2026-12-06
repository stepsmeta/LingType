# LingType 完整功能规格与实现计划（对标头部竞品）

> v1.0 ｜ 2026-12-05 ｜ 原则：每个模块对标垂类第一，**完整实现而非半成品**；逐模块交付并验证。
> 竞品依据：docs/research/03-competitors-and-design.md（一手核实）。

状态图例：✅ 已实现 ｜ 🔶 部分 ｜ ⬜ 待实现

---

## 0. 全局基础设施（所有模块依赖）

| 功能 | 对标 | 状态 | 说明 |
|---|---|---|---|
| 开机自启 | 全部 | ⬜ | SMAppService.loginItem 注册，装完即常驻 |
| 全局快捷键中枢 | Raycast | 🔶 | Carbon 注册已有；缺冲突检测/自定义/导入导出 |
| 快捷键自定义 UI | Raycast/Things | ⬜ | 录制控件 + 冲突提示 |
| 权限引导页 | VoiceInk | ⬜ | 逐项状态 + 一键直达系统设置 |
| 统一产物浮条 | CleanShot Quick Access | 🔶 | 截图已有；需复用到转录/AI |
| 模块开关零驻留 | Maccy | 🔶 | 开关已有；需确保关闭即停监听/卸热键 |
| 深色/浅色 + Liquid Glass | 原生 | 🔶 | 材质双轨已有 |
| 设置窗口 | Things | 🔶 | 已有骨架；需补全各页 |

**默认热键（避开系统冲突）**：Chat `⌥Space`｜剪贴板 `⌘⇧V`｜截图 `⌘⇧2`｜语音 `⌃⌥D`（改：原 ⌃⌥Space 与系统输入法切换冲突）｜输入中 `=` 问 AI。

---

## 1. 智能输入法（对标：微信键盘 Mac / 搜狗 / Rime）

| 功能 | 对标 | 状态 | 优先级 |
|---|---|---|---|
| 全拼/简拼音节切分 | 全部 | ✅ | P0 |
| **真实大词库**（rime-ice，GPL 兼容） | Rime | ✅ | P0 |
| 整句拼音输入（Viterbi） | 微信/搜狗 | ✅ | P0 |
| 候选词翻页/横竖排 | 全部 | ✅ 翻页 | P0 |
| 用户词库自学习 | 全部 | ✅ | P0 |
| 个人词库图形编辑器 | Rime 易用化 | ⬜ | P1 |
| AI 语义重排 | 微信拼写Plus | ✅ | P0 |
| 整句纠错 | 微信一键改错 | 🔶 引擎有 | P1 |
| 下一词联想 | 搜狗 | 🔶 引擎有 | P1 |
| 输入中 `=` 问 AI | 微信 | ✅ | P0 |
| 候选栏内联剪贴板 | 微信 | ⬜ | P1 |
| 中英混输/模糊音/双拼 | 全部 | ⬜ | P1 |
| 简繁切换 | 全部 | ⬜ | P1 |
| 边写边译 | 微信 | ⬜ | P2 |
| per-app 兼容表 | macSKK | ⬜ | P1 |
| 表情/符号面板 | 微信 | ⬜ | P2 |

**关键缺口**：当前只有演示词库（十几词），必须接 librime + 合规大词库才算可用输入法。

---

## 2. 语音听写（对标：Wispr Flow / Superwhisper / Aqua / Voibe）

| 功能 | 对标 | 状态 | 优先级 |
|---|---|---|---|
| 全局任意 App 听写 | 全部 | ✅ | P0 |
| Push-to-talk 按住说话 | Aqua/Voibe | ✅ | P0 |
| Toggle 模式 | Superwhisper | ✅ | P0 |
| 流式实时字幕 | 全部 | ✅ | P0 |
| 光标处自动落字 | 全部 | ✅ | P0 |
| 三级降级落字 | Jabber | 🔶 一级 | P1 |
| **去口水词/AI 润色** | Wispr/Aqua | ✅ | P0 |
| **Mode 绑定 App 调语气** | Superwhisper | ✅ | P1 |
| 个人词库热词 | Superwhisper | ✅ | P1 |
| 中英混排排版 | Aqua | ✅ | P1 |
| 多语言/方言 | Qwen3-ASR | 🔶 系统引擎 | P1 |
| 长录音转写/会议 | MacWhisper | ⬜ | P2 |
| 语音/润色模型分离选择 | Superwhisper | ⬜ | P2 |
| 听写历史 | Wispr | ⬜ | P2 |

**关键缺口**：无 AI 润色（去口水词），这是付费听写产品的核心卖点。

---

## 3. 截图 + 标注 + OCR（对标：CleanShot X / Shottr / Snipaste / Xnip）★重点完整实现

| 功能 | 对标 | 状态 | 优先级 |
|---|---|---|---|
| 区域截图 | 全部 | ✅ | P0 |
| 窗口截图（悬停高亮） | CleanShot | ⬜ | P0 |
| 全屏截图 | 全部 | ⬜ | P0 |
| 记住上次选区/重拍 | CleanShot | ⬜ | P1 |
| 截图后 Quick Access 浮条 | CleanShot | ✅ | P0 |
| 浮条拖拽到任意 App | CleanShot | ⬜ | P0 |
| 浮条自动消失/可恢复 | CleanShot | 🔶 | P1 |
| **标注：箭头**（多样式） | CleanShot | ✅ | P0 |
| **标注：矩形/填充矩形** | CleanShot | ✅ 矩形 | P0 |
| **标注：椭圆/直线** | CleanShot | ✅ | P0 |
| **标注：文字**（多预设） | CleanShot | ✅ | P0 |
| **标注：马赛克**（随机化防还原） | CleanShot | ✅ | P0 |
| **标注：模糊** | CleanShot | ✅ | P0 |
| **标注：高亮荧光笔** | CleanShot | ✅ | P1 |
| **标注：Spotlight 聚光** | CleanShot | ⬜ | P1 |
| **标注：序号徽章** | CleanShot/Xnip | ✅ | P1 |
| **标注：画笔/自动平滑** | CleanShot | ✅ 画笔 | P1 |
| **裁剪** | CleanShot | 🔶 设定区域 | P0 |
| 撤销/重做 | 全部 | ✅ | P0 |
| **OCR 文字识别**（设备端） | CleanShot/Shottr | ✅ | P0 |
| **OCR 信息提取**（链接/电话/邮箱） | Shottr | ⬜ | P1 |
| OCR 点哪行复制哪行 | CleanShot | ⬜ | P1 |
| 贴图 Pin（缩放/透明度/穿透） | Snipaste/CleanShot | ⬜ | P1 |
| 方向键微移贴图 | CleanShot | ⬜ | P2 |
| 取色器 | Shottr | ⬜ | P2 |
| 屏幕标尺 | Shottr | ⬜ | P2 |
| 滚动截图 | CleanShot/Shottr | ⬜ | P2 |
| 背景美化/Auto Balance | CleanShot | ⬜ | P2 |
| 可再编辑工程文件 | CleanShot | ⬜ | P2 |
| 复制到剪贴板/保存 PNG | 全部 | ✅ | P0 |
| 标注画布快捷键体系 | CleanShot | ⬜ | P0 |

**交付目标**：本轮完整实现 P0 标注套件（箭头/矩形/椭圆/直线/文字/马赛克/模糊/裁剪/撤销重做）+ OCR + 浮条 + 复制保存，达到"截图即可专业标注"。

---

## 4. 剪贴板管理（对标：Paste / Maccy / Raycast）

| 功能 | 对标 | 状态 | 优先级 |
|---|---|---|---|
| 历史监听（changeCount） | Maccy | ✅ | P0 |
| 隐私类型跳过 | Maccy | ✅ | P0 |
| 文本/图片/文件全类型 | Paste | ✅ | P0 |
| 输入即搜 | Raycast | ✅ | P0 |
| 回车粘贴 | Raycast | ✅ | P0 |
| 安全粘贴事务 | Maccy | ✅ | P0 |
| 删除/清空 | Maccy | ✅ | P0 |
| 富预览（右栏） | Paste/Raycast | ✅ | P1 |
| Pin 收藏 | Paste | ✅ | P1 |
| Pinboards 分组看板 | Paste | ⬜ | P2 |
| 按来源 App/时间筛选 | Paste | ⬜ | P1 |
| 类型过滤（⌘P） | Raycast | ✅ | P1 |
| 图片缩略图 | Paste | ✅ 预览 | P1 |
| 持久化（JSON+图片文件；SQLite 待扩展） | Maccy | ✅ | P0 |
| 预测式排序 | Paste | ⬜ | P2 |
| iCloud 同步 | Paste | ⬜ | P2 |
| MCP 暴露给外部 AI | Paste | ⬜ | P2 |

**关键缺口**：仅内存存储（重启丢失）、仅文本类型。需 SQLite 持久化 + 图片/文件。

---

## 5. AI Chat（对标：Raycast AI / ChatGPT Mac / Perplexity）

| 功能 | 对标 | 状态 | 优先级 |
|---|---|---|---|
| ⌥Space 浮窗 | ChatGPT | ✅ | P0 |
| 多厂商 BYOK | Raycast | ✅ | P0 |
| SSE 流式 | 全部 | ✅ | P0 |
| Keychain 存 Key | Raycast | ✅ | P0 |
| 自定义 OpenAI 兼容端点 | MacWhisper | ✅ | P0 |
| 会话历史持久化 | ChatGPT | ✅ | P1 |
| 选中文字即问 | ChatGPT/Raycast | ✅ | P1 |
| 上下文来源横幅 | ChatGPT | ✅ 上下文条 | P1 |
| 剪贴板引用为上下文 | Paste MCP | ✅ | P1 |
| 预设 Agents（角色+模型） | Raycast | ⬜ | P2 |
| Review→Apply 改写 | ChatGPT | ⬜ | P2 |
| 本地模型 Chat（MLX） | Raycast | ✅ | P1 |
| Markdown 渲染 | 全部 | ✅ 行内 | P1 |
| 多模型对比 | Raycast | ⬜ | P2 |

---

## 实现计划（逐模块完整交付，避免半成品）

| 轮次 | 交付 | 验证标准 |
|---|---|---|
| **R1（本轮）** | 全局基础设施修复（自启/热键冲突/自定义）+ **截图标注完整套件** | 截图→标注（箭头/形状/文字/马赛克/模糊/裁剪/撤销）→OCR→复制/保存/贴图 全链路可用 |
| R2 | 输入法真实词库（librime）+ 整句输入 + 自学习 | 日常中文打字可用，候选准确 |
| R3 | 语音 AI 润色 + Push-to-talk + Mode 绑定 App | 听写无需修改率 ≥80% |
| R4 | 剪贴板持久化 + 全类型 + Pin + 富预览 | 重启不丢，图片/文件可管理 |
| R5 | Chat 会话历史 + 选中即问 + 上下文引用 + Markdown | 完整 AI 工作流 |
| R6 | 各模块 P2 深化 + 微调管线 + 公证发布 | 对标竞品完整度 |

> 说明：五个专业级工具的完整对标是数周工程量，无法单轮全部完成。本计划按"每轮一个模块做到完整可用"推进，杜绝半成品。本轮先把用户明确点名的**截图模块做到专业级完整**，并修复全局热键/自启。