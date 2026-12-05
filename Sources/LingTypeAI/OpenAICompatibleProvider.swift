import Foundation
import LingTypeCore

/// OpenAI 兼容云端 Chat 客户端（SSE 流式）。
/// 百炼 / MiniMax / DeepSeek / Ollama / 任意兼容端点共用。
public struct OpenAICompatibleProvider: ChatProvider {
    public let id: String
    public let displayName: String
    public let config: ProviderConfig
    private let apiKey: String
    private let session: URLSession

    public init(config: ProviderConfig, apiKey: String, session: URLSession = .shared) {
        self.id = config.id
        self.displayName = config.name
        self.config = config
        self.apiKey = apiKey
        self.session = session
    }

    public func stream(messages: [ChatMessage], options: GenerationOptions)
        -> AsyncThrowingStream<String, Error>
    {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let request = try makeRequest(messages: messages, options: options)
                    let (bytes, response) = try await session.bytes(for: request)
                    guard let http = response as? HTTPURLResponse else {
                        throw ProviderError.invalidResponse
                    }
                    guard http.statusCode == 200 else {
                        var body = Data()
                        for try await byte in bytes { body.append(byte) }
                        throw ProviderError.http(status: http.statusCode,
                                                 message: Self.parseErrorMessage(body))
                    }
                    for try await line in bytes.lines {
                        if Task.isCancelled { break }
                        if let delta = Self.parseSSELine(line) {
                            continuation.yield(delta)
                        } else if line.trimmingCharacters(in: .whitespaces) == "data: [DONE]" {
                            break
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func makeRequest(messages: [ChatMessage], options: GenerationOptions) throws -> URLRequest {
        guard let url = URL(string: config.baseURL + "/chat/completions") else {
            throw ProviderError.invalidURL(config.baseURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(
            withJSONObject: Self.makeRequestBody(config: config, messages: messages, options: options))
        return request
    }

    // MARK: - 可单测的纯函数

    static func makeRequestBody(config: ProviderConfig, messages: [ChatMessage],
                                options: GenerationOptions) -> [String: Any] {
        var body: [String: Any] = [
            "model": config.defaultModel,
            "stream": true,
            "messages": messages.map { ["role": $0.role.rawValue, "content": $0.content] },
            "temperature": options.temperature,
            "top_p": options.topP,
            "max_tokens": options.maxTokens,
        ]
        // Qwen 系思考开关（raw HTTP 下直接放顶层；默认关闭以保低延迟）
        if config.quirks.supportsThinkingToggle {
            body["enable_thinking"] = options.enableThinking
        }
        return body
    }

    /// 解析一行 SSE，返回增量文本；非内容行返回 nil。
    static func parseSSELine(_ line: String) -> String? {
        guard line.hasPrefix("data:") else { return nil }
        let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
        guard payload != "[DONE]", let data = payload.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = obj["choices"] as? [[String: Any]],
              let delta = choices.first?["delta"] as? [String: Any],
              let content = delta["content"] as? String, !content.isEmpty
        else { return nil }
        return content
    }

    /// 兼容两种错误信封：标准 {"error":{...}} 与 MiniMax {"type":"error","error":{...},"http_code":"401"}
    static func parseErrorMessage(_ data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return String(data: data, encoding: .utf8)
        }
        if let err = obj["error"] as? [String: Any] {
            return err["message"] as? String
        }
        if let err = obj["error"] as? String { return err }
        return obj["message"] as? String
    }
}

public enum ProviderError: Error, LocalizedError {
    case invalidURL(String)
    case invalidResponse
    case http(status: Int, message: String?)

    public var errorDescription: String? {
        switch self {
        case .invalidURL(let s): return "无效的 Provider 地址：\(s)"
        case .invalidResponse: return "服务端响应异常"
        case .http(let status, let message): return "HTTP \(status)：\(message ?? "未知错误")"
        }
    }
}