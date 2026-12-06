import Foundation
import LingTypeCore
import MLXLLM
import MLXLMCommon
import MLXHuggingFace
import HuggingFace
import Tokenizers

/// 宿主进程内的本地 LLM 引擎（L1/L2）。
/// 设计：懒加载 + 登录预热；所有方法失败时返回安全兜底，绝不抛给 IME。
public actor LocalMLXEngine {
    public static let shared = LocalMLXEngine()

    public static let modelID = "mlx-community/Qwen3.5-0.8B-4bit"

    private var container: ModelContainer?
    private var loadingTask: Task<ModelContainer, Error>?
    public private(set) var isReady = false

    public init() {}

    /// 登录/启动时调用：加载模型 + 跑一次 dummy 推理预热 Metal kernel（冷启动 ~5s 在此消化）。
    public func warmup() async {
        do {
            let c = try await ensureContainer()
            _ = try? await generate(container: c, prompt: "你好", maxTokens: 4)
            isReady = true
            NSLog("LingType MLX engine ready")
        } catch {
            NSLog("LingType MLX warmup failed: \(error)")
        }
    }

    private func ensureContainer() async throws -> ModelContainer {
        if let container { return container }
        if let loadingTask { return try await loadingTask.value }
        let task = Task<ModelContainer, Error> {
            try await #huggingFaceLoadModelContainer(
                configuration: ModelConfiguration(id: Self.modelID))
        }
        loadingTask = task
        let c = try await task.value
        container = c
        return c
    }

    private func generate(container: ModelContainer, prompt: String, maxTokens: Int) async throws -> String {
        let input = try await container.prepare(input: UserInput(prompt: prompt))
        let params = GenerateParameters(maxTokens: maxTokens, temperature: 0.0, topP: 1.0)
        var output = ""
        let stream = try await container.generate(input: input, parameters: params)
        for await event in stream {
            if case .chunk(let text) = event { output += text }
        }
        return output
    }

    private func run(prompt: String, maxTokens: Int) async -> String? {
        do {
            let c = try await ensureContainer()
            return try await generate(container: c, prompt: prompt, maxTokens: maxTokens)
        } catch {
            NSLog("LingType MLX generate failed: \(error)")
            return nil
        }
    }

    // MARK: - L1 能力（供 XPC 服务调用）

    /// 候选语义重排：输出序号序列，解析失败回退原序。
    public func rerank(candidates: [String], context: String) async -> [String] {
        guard candidates.count > 1 else { return candidates }
        let list = candidates.enumerated().map { "\($0.offset + 1).\($0.element)" }.joined(separator: " ")
        let prompt = """
        你是中文输入法候选词排序器。根据上文语境，将候选词按合适程度从高到低排序。
        上文：\(String(context.suffix(50)))
        候选：\(list)
        只输出排序后的序号，用英文逗号分隔，不要输出任何其他内容。
        """
        guard let out = await run(prompt: prompt, maxTokens: 24) else { return candidates }
        let indices = out.split { !$0.isNumber }.compactMap { Int($0) }
        var seen = Set<Int>()
        var result: [String] = []
        for i in indices where i >= 1 && i <= candidates.count && !seen.contains(i) {
            seen.insert(i)
            result.append(candidates[i - 1])
        }
        for (i, c) in candidates.enumerated() where !seen.contains(i + 1) { result.append(c) }
        return result.isEmpty ? candidates : result
    }

    /// 下一词联想：每行一个候选。
    public func predictNext(context: String) async -> [String] {
        guard !context.isEmpty else { return [] }
        let prompt = """
        根据上文，预测作者接下来最可能输入的 3 个词或短语（2-6 字），每行一个，不要编号和解释。
        上文：\(String(context.suffix(80)))
        """
        guard let out = await run(prompt: prompt, maxTokens: 40) else { return [] }
        return out.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && $0.count <= 12 }
            .prefix(3)
            .map { String($0) }
    }

    /// 整句纠错。
    public func correctSentence(_ text: String) async -> String? {
        guard !text.isEmpty else { return nil }
        let prompt = "修正下面句子的错别字、语法和标点，保持原意，只输出修正后的句子：\n\(text)"
        guard let out = await run(prompt: prompt, maxTokens: min(300, text.count * 2 + 20)) else { return nil }
        let cleaned = out.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    /// 输入流内 `=` 问答。
    public func askInline(prompt: String, context: String) async -> String? {
        let full = context.isEmpty ? prompt : "参考上下文：\(String(context.suffix(100)))\n问题：\(prompt)"
        guard let out = await run(prompt: full, maxTokens: 200) else { return nil }
        let cleaned = out.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    /// 本地模型流式对话（ChatML 格式）。失败时流以错误结束，调用方回退。
    public func streamChat(messages: [ChatMessage]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    let container = try await ensureContainer()
                    var prompt = messages.map { m -> String in
                        "<|im_start|>\(m.role.rawValue)\n\(m.content)<|im_end|>\n"
                    }.joined()
                    prompt += "<|im_start|>assistant\n"
                    let input = try await container.prepare(input: UserInput(prompt: prompt))
                    let params = GenerateParameters(maxTokens: 512, temperature: 0.7, topP: 0.95)
                    let stream = try await container.generate(input: input, parameters: params)
                    for await event in stream {
                        if case .chunk(let text) = event { continuation.yield(text) }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    /// 语音听写润色：去口水词、补标点、中英混排空格、专有名词大小写。
    public func polishDictation(_ text: String, tone: String) async -> String? {
        guard !text.isEmpty else { return nil }
        let style = tone.isEmpty ? "通顺的书面" : tone
        let prompt = """
        你是语音听写后处理器。将下面的口述文本整理为\(style)文本：
        1. 删除口水词（嗯、呃、啊、那个、就是说、然后就是、emmm 等）
        2. 补全标点；中文与英文/数字之间加空格；专有名词保留正确大小写
        3. 不改变原意，不增删信息，不解释
        只输出整理后的文本：
        \(text)
        """
        guard let out = await run(prompt: prompt, maxTokens: min(400, text.count * 2 + 30)) else { return nil }
        let cleaned = out.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }
}