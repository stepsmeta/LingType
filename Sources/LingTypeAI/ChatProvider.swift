import Foundation
import LingTypeCore

/// 统一 Chat 抽象：本地 MLX 引擎与云端 OpenAI 兼容服务都实现此协议。
public protocol ChatProvider: Sendable {
    var id: String { get }
    var displayName: String { get }
    func stream(messages: [ChatMessage], options: GenerationOptions)
        -> AsyncThrowingStream<String, Error>
}

/// 云端 Provider 配置（BYOK）。apiKey 存 Keychain，此结构只存引用名。
public struct ProviderConfig: Codable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var baseURL: String
    public var defaultModel: String
    /// Keychain item 名
    public var apiKeyAccount: String
    public var quirks: Quirks

    public struct Quirks: Codable, Sendable {
        /// Qwen 系：extra_body {"enable_thinking": false}
        public var supportsThinkingToggle: Bool
        /// MiniMax 错误信封 {"type":"error","error":{...}} vs 标准 {"error":{...}}
        public var minimaxErrorEnvelope: Bool

        public init(supportsThinkingToggle: Bool = false, minimaxErrorEnvelope: Bool = false) {
            self.supportsThinkingToggle = supportsThinkingToggle
            self.minimaxErrorEnvelope = minimaxErrorEnvelope
        }
    }

    public init(id: String, name: String, baseURL: String, defaultModel: String,
                apiKeyAccount: String, quirks: Quirks = Quirks()) {
        self.id = id
        self.name = name
        self.baseURL = baseURL
        self.defaultModel = defaultModel
        self.apiKeyAccount = apiKeyAccount
        self.quirks = quirks
    }
}

/// 预设厂商（endpoint 已于 2026-12-05 实测探活，见 docs/research/01 §5）
public enum ProviderPresets {
    public static let bailianCN = ProviderConfig(
        id: "bailian-cn", name: "阿里百炼（北京）",
        baseURL: "https://dashscope.aliyuncs.com/compatible-mode/v1",
        defaultModel: "qwen-plus", apiKeyAccount: "lingtype.bailian-cn",
        quirks: .init(supportsThinkingToggle: true))
    public static let bailianIntl = ProviderConfig(
        id: "bailian-intl", name: "阿里百炼（国际）",
        baseURL: "https://dashscope-intl.aliyuncs.com/compatible-mode/v1",
        defaultModel: "qwen-plus", apiKeyAccount: "lingtype.bailian-intl",
        quirks: .init(supportsThinkingToggle: true))
    public static let minimax = ProviderConfig(
        id: "minimax", name: "MiniMax",
        baseURL: "https://api.minimaxi.com/v1",
        defaultModel: "MiniMax-Text-01", apiKeyAccount: "lingtype.minimax",
        quirks: .init(minimaxErrorEnvelope: true))
    public static let deepseek = ProviderConfig(
        id: "deepseek", name: "DeepSeek",
        baseURL: "https://api.deepseek.com/v1",
        defaultModel: "deepseek-chat", apiKeyAccount: "lingtype.deepseek")
    public static let ollama = ProviderConfig(
        id: "ollama", name: "Ollama（本机）",
        baseURL: "http://127.0.0.1:11434/v1",
        defaultModel: "qwen3:0.6b", apiKeyAccount: "lingtype.ollama")
    /// 内置本地模型（不联网、无需 Key）
    public static let local = ProviderConfig(
        id: "local", name: "本地 Qwen3.5",
        baseURL: "", defaultModel: "mlx-community/Qwen3.5-0.8B-4bit",
        apiKeyAccount: "lingtype.local")

    public static let all = [local, bailianCN, bailianIntl, minimax, deepseek, ollama]
}