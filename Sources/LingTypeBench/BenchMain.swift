import Foundation
import MLXLLM
import MLXLMCommon
import MLXHuggingFace
import HuggingFace
import Tokenizers

/// M0 实机跑分：Qwen3.5-0.8B-4bit 在输入法场景的关键指标。
/// 用法：swift run -c release LingTypeBench
/// 环境变量：LINGTYPE_MODEL（默认 mlx-community/Qwen3.5-0.8B-4bit）
@main
struct LingTypeBench {
    static func main() async throws {
        let env = ProcessInfo.processInfo.environment
        let modelID = env["LINGTYPE_MODEL"] ?? "mlx-community/Qwen3.5-0.8B-4bit"

        print("== LingType MLX Benchmark ==")
        print("Model: \(modelID)")
        print("Machine: \(machineSummary())")

        // 1. 模型加载（冷启动耗时）
        let loadStart = Date()
        let container = try await #huggingFaceLoadModelContainer(
            configuration: ModelConfiguration(id: modelID))
        print(String(format: "Load: %.1f s", Date().timeIntervalSince(loadStart)))

        let params = GenerateParameters(maxTokens: 24, temperature: 0.0, topP: 1.0)

        // 2. 输入法典型短 prompt：首 token 延迟 + 生成速度
        let prompts = [
            "请补全这句话，只输出补全内容：今天的天气真",
            "把下面的拼音转成通顺中文，只输出结果：wo men ming tian qu gong yuan",
        ]
        var coldTTFT: Double = 0
        for (index, prompt) in prompts.enumerated() {
            let result = try await runOnce(container: container, prompt: prompt, params: params)
            if index == 0 { coldTTFT = result.ttftMs }
            print(String(format: "TTFT: %.0f ms | total: %.0f ms | tok/s: %.1f | prepare: %.1f ms",
                         result.ttftMs, result.totalMs, result.tokensPerSecond, result.prepareMs))
            let trimmed = result.output.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
            print("  output: \(trimmed)")
        }

        // 3. 连续第二次调用（容器已热，观察预热效果）
        let warm = try await runOnce(container: container, prompt: prompts[0], params: params)
        print(String(format: "Warm rerun TTFT: %.0f ms (首次对照: %.0f ms)", warm.ttftMs, coldTTFT))

        // 4. 逐键增量（同会话前缀缓存复用）：模拟 typing 逐步追加，观察 TTFT 稳定性
        let session = ChatSession(container)
        let base = "请补全这句话：我今天早上起床后先刷牙洗脸然后"
        for suffix in ["吃", "吃了", "吃了早餐", "吃了早餐就", "吃了早餐就出门"] {
            let t = Date()
            var first = true
            var ttft = 0.0
            do {
                for try await _ in session.streamResponse(to: base + suffix) {
                    if first { ttft = Date().timeIntervalSince(t) * 1000; first = false }
                }
            } catch { }
            print(String(format: "Incremental TTFT: %.0f ms  (+%@)", ttft, suffix))
        }

        // 5. 内存占用
        if let evidence = try? await container.memory() {
            print("Memory: \(evidence)")
        }
        print("== done ==")
    }

    struct RunResult {
        var output = ""
        var ttftMs: Double = 0
        var totalMs: Double = 0
        var prepareMs: Double = 0
        var tokensPerSecond: Double = 0
    }

    static func runOnce(container: ModelContainer, prompt: String,
                        params: GenerateParameters) async throws -> RunResult {
        var result = RunResult()

        let prepStart = Date()
        let input = try await container.prepare(input: UserInput(prompt: prompt))
        result.prepareMs = Date().timeIntervalSince(prepStart) * 1000

        let genStart = Date()
        var isFirst = true
        let stream = try await container.generate(input: input, parameters: params)
        for await event in stream {
            switch event {
            case .chunk(let text):
                if isFirst {
                    result.ttftMs = Date().timeIntervalSince(genStart) * 1000
                    isFirst = false
                }
                result.output += text
            case .info(let info):
                result.tokensPerSecond = info.tokensPerSecond
            default:
                break
            }
        }
        result.totalMs = Date().timeIntervalSince(genStart) * 1000
        return result
    }

    static func machineSummary() -> String {
        let process = ProcessInfo.processInfo
        let mem = Double(process.physicalMemory) / 1_073_741_824
        return String(format: "macOS %@, %.0f GB RAM", process.operatingSystemVersionString, mem)
    }
}