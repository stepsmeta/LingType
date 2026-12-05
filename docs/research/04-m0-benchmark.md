# M0 实机跑分：Qwen3.5-0.8B-4bit on M1 Pro

> 日期：2026-12-05 ｜ 机器：M1 Pro / 16GB / macOS 26.5.2 ｜ 工具：`LingTypeBench`（mlx-swift-lm 3.33.0，Release，xcodebuild + Metal Toolchain）

## 结果

| 指标 | 数值 | 目标 | 判定 |
|---|---|---|---|
| 模型加载 | 3.5 s | — | 需登录时预加载，用户不可感知 |
| **冷启动首次推理（含 Metal kernel 预热）** | 5435 ms | — | **必须预热**：宿主启动后跑一次 dummy prompt |
| **稳态 TTFT（第 2 个 prompt）** | **103 ms** | <100 ms | 接近达标（略超） |
| **热态 TTFT（重复 prompt）** | **53 ms** | <100 ms | ✅ 达标 |
| 生成速度 | 51–133 tok/s | — | 足够候选联想（一次 3–8 token） |
| 模型内存（4bit 权重） | **424 MB** | <1.2 GB | ✅ 优秀 |

输出样例：`今天的天气真舒服！`（补全任务，质量可用）。

## 解读

1. **内存与体积完全达标**：424MB 权重 + 运行时开销，menu bar 宿主常驻无压力。
2. **稳态 TTFT 53–103ms**：达标边缘；首个 warm prompt 103ms 略超目标，需优化（prompt 模板精简、MTP、前缀缓存复用）。
3. **冷启动 5.4s 是隐患**：必须在宿主启动时后台预加载 + warmup，否则用户第一次打字会感知到卡顿（IME 侧有 80ms 超时会先出传统候选，不会卡死，但 AI 增强会缺席几秒）。
4. 下一轮需验证：**逐键前缀缓存复用**（`PromptCacheReusePolicy`）、MTP 自投机 A/B、Qwen3-0.6B 稠密对照。

## 环境发现（对开发/文档至关重要）

| 发现 | 处理 |
|---|---|
| GitHub git 协议不可达（api/codeload 可用） | `scripts/local-mirrors.sh`：codeload tarball → 本地 git 仓库 + SPM mirror（含 mlx/mlx-c 子模块补入） |
| mlx-swift 0.33.0 manifest 要求 tools 6.3 | 本地镜像降级为 6.2（`(experimentalCGen)` 无实际调用），Swift 6.2.3 工具链可编译 |
| **SwiftPM 命令行不编译 Metal shader** | 用 `xcodebuild -scheme LingTypeBench -skipMacroValidation`（Xcode 构建） |
| Xcode 26 未内置 Metal Toolchain | `xcodebuild -downloadComponent MetalToolchain`（704MB，一次性） |
| Xcode 默认拒绝第三方宏 | `-skipMacroValidation` |
| HuggingFace 直连不可用 | `HF_ENDPOINT=https://hf-mirror.com`（swift-huggingface 原生支持） |
| `main.swift` + `@main` 冲突 | 入口文件不能命名 main.swift（已改 BenchMain.swift） |

## 复测（同机二次运行，Metal shader 已编译缓存）

| 指标 | 数值 |
|---|---|
| 加载 | 2.6 s |
| 首次 TTFT | 68 ms（**不再 5.4s**——冷启动仅首次编译 Metal shader 时出现，之后进程级缓存） |
| 稳态 TTFT | 34–68 ms |
| 生成速度 | 149–237 tok/s |

**逐键增量测试（ChatSession 累积上下文）**：TTFT 随轮次增长 147→235→346→501ms。
**结论：输入法重排不能用累积式 ChatSession**（上下文越滚越长）。正确做法是 `LocalMLXEngine` 采用的**短新鲜 prompt**（每次只喂候选+少量上文，34–68ms 稳定）。长上下文场景的前缀缓存裁剪（`PromptCacheReusePolicy`）留待 M1 优化。

## 复现

```bash
./scripts/bench.sh   # 内含镜像/环境变量/构建/运行全流程
```