import Foundation

/// 一个输入候选。L0 传统引擎产出，L1 LLM 只做重排/增强。
public struct Candidate: Identifiable, Hashable, Sendable {
    public var id: String { text }
    public let text: String
    /// 来源：traditional（librime/n-gram）或 ai（LLM 重排/联想）
    public let source: Source
    public let score: Double

    public enum Source: String, Sendable { case traditional, ai }

    public init(text: String, source: Source = .traditional, score: Double = 0) {
        self.text = text
        self.source = source
        self.score = score
    }
}

/// Chat 消息（本地 MLX 与云端 Provider 共用）。
public struct ChatMessage: Codable, Sendable {
    public enum Role: String, Codable, Sendable { case system, user, assistant }
    public let role: Role
    public let content: String

    public init(role: Role, content: String) {
        self.role = role
        self.content = content
    }
}

public struct GenerationOptions: Sendable {
    public var temperature: Double
    public var topP: Double
    public var maxTokens: Int
    /// Qwen 系默认关闭思考模式（输入法场景要低延迟）
    public var enableThinking: Bool

    public init(temperature: Double = 1.0, topP: Double = 0.95,
                maxTokens: Int = 512, enableThinking: Bool = false) {
        self.temperature = temperature
        self.topP = topP
        self.maxTokens = maxTokens
        self.enableThinking = enableThinking
    }
}