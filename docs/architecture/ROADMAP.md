# LingType 开发路线图

> v0.1 ｜ 2026-12-05 ｜ 原则：每个里程碑结束都有可日常使用的产物；打字链路永远先行

## M0 — 技术验证（当前阶段）
**目标：把最大不确定性消掉，再写产品代码。**
- [x] SPM 骨架 + IMK 最小输入法构建/签名/安装到 ~/Library/Input Methods，TIS 注册+启用成功（`.Hans enabled=true`）；**系统设置可见 + TextEdit 实打需用户注销重登后验证**
- [x] IME↔宿主 命名 Mach XPC 链路代码打通（异步重排 + 80ms 超时 + compositionID 版本号，编译通过）；沙盒 entitlements 验证留到 Developer ID 签名阶段
- [x] **实机跑分（M1 Pro 16GB 实测，见 docs/research/04）**：Qwen3.5-0.8B-4bit 加载 3.5s、稳态 TTFT 53–103ms、133 tok/s、权重内存 424MB；冷启动 5.4s 需预热。**待补：逐键前缀缓存复用、MTP A/B、Qwen3-0.6B 对照**
- [ ] Qwen3-ASR-0.6B-4bit 流式端到端延迟 + 中文实测 WER；「流式灰字幕+离线定稿」双跑开销
- [ ] mlx-swift-lm 3.x / mlx-audio-swift 集成 spike（锁版本）
- [ ] CGEvent 分块落字在 TextEdit/VSCode 终端/Slack/微信 四类 App 验证
- [ ] 词库收编：rime-ice（GPL-3.0，与项目许可证一致）+ 保留版权声明；LICENSE 落库
- 门禁：延迟数据达标或确定兜底模型；否则调整架构再继续

## M1 — 输入法 MVP（可日用）
- L0：librime 集成 + 自建基础词库 + 个人词库编辑器
- L1：0.8B 常驻重排/联想/纠错（异步 + 80ms 超时 + 版本号）
- 候选窗 Glass/材质双轨、横竖排、per-app 兼容表 v1
- 宿主 menu bar 形态、权限引导、零成本安装脚本（~/Library/Input Methods）+ Sparkle 自动更新
- 窄域微调 v1（云 GPU QLoRA：重排/纠错任务）+ 评测集
- GitHub Actions CI（build/test）、CONTRIBUTING、per-app 兼容性 issue 模板
- 产出：自己与种子用户日常主力使用

## M2 — 语音听写（付费点成立）
- Push-to-talk（按住 fn）+ 听写状态条 + 三级降级落字
- 去口水词/中英混排润色（微调 v2）+ Mode 绑定 App + 词库热词
- 输入中 `=` 问 AI + 候选栏内联剪贴板
- 产出：中文听写无需修改率 ≥80%；GitHub 公开首个可用版本（MVP 开源发布）

## M3 — 剪贴板 + 统一浮条 + Chat 浮窗
- ClipboardKit 全类型 + Pinboards + 隐私过滤 + 自动粘贴
- 统一产物浮条组件（截图/转录/AI 回答共用）
- ⌥Space Chat 浮窗 + BYOK Provider 配置（百炼/MiniMax/DeepSeek/自定义/Ollama）+ 选中即问 Review→Apply
- 产出：五模块中四个可用；Homebrew tap 一条命令安装；v1.0 开源正式版

## M4 — 截图 OCR 链路 + 标注
- SCK 截图（区域/窗口/记住选区）+ Vision OCR → 候选词/剪贴板/Chat
- 标注画布 v1（箭头/矩形/文字/马赛克）+ 贴图 Pin
- 边写边译、长录音转写
- 产出：功能完整度对标 PRD 一期范围

## M5+ — 深化
滚动截图 / 个人 LoRA 端侧增量 / 剪贴板 MCP / 预测式排序 / iCloud 同步 / 方言模式 / 社区词库贡献机制

## 训练与工程并行轨
- 数据管线（training/）从 M0 开始积累：错字对、口水词对、混排排版对、拼音对齐语料
- 微调算力零现金成本优先：窄域小数据 LoRA 本机 Mac 可跑（GDN 慢 4.2× 但小数据可行）/ 免费 Colab·Kaggle；租云 GPU 为可选
- 评测先行：每个微调版本过「重排命中率 / 纠错 F1 / 无需修改率」三关才准发
- CI：GitHub Actions build/test（公开仓库免费）；发布走 Developer ID 签名 + 公证（已有账号，`scripts/release.sh`）