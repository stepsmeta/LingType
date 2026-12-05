import XCTest
import LingTypeCore
@testable import LingTypeAI

final class OpenAICompatibleProviderTests: XCTestCase {
    func testSSEContentDelta() {
        let line = #"data: {"choices":[{"delta":{"content":"你好"}}]}"#
        XCTAssertEqual(OpenAICompatibleProvider.parseSSELine(line), "你好")
    }

    func testSSENonContentLines() {
        XCTAssertNil(OpenAICompatibleProvider.parseSSELine("data: [DONE]"))
        XCTAssertNil(OpenAICompatibleProvider.parseSSELine(": keep-alive"))
        XCTAssertNil(OpenAICompatibleProvider.parseSSELine(#"data: {"choices":[{"delta":{"role":"assistant"}}]}"#))
    }

    func testThinkingToggleOnlyForQwen() {
        let messages = [ChatMessage(role: .user, content: "hi")]
        let qwen = OpenAICompatibleProvider.makeRequestBody(
            config: ProviderPresets.bailianCN, messages: messages, options: GenerationOptions())
        XCTAssertEqual(qwen["enable_thinking"] as? Bool, false)

        let minimax = OpenAICompatibleProvider.makeRequestBody(
            config: ProviderPresets.minimax, messages: messages, options: GenerationOptions())
        XCTAssertNil(minimax["enable_thinking"])
        XCTAssertEqual(minimax["stream"] as? Bool, true)
    }

    func testStandardErrorEnvelope() {
        let data = Data(#"{"error":{"message":"No API-key provided.","code":"401"}}"#.utf8)
        XCTAssertEqual(OpenAICompatibleProvider.parseErrorMessage(data), "No API-key provided.")
    }

    func testMinimaxErrorEnvelope() {
        let data = Data(#"{"type":"error","error":{"message":"login fail: Please carry the API secret key (1004)"},"http_code":"401"}"#.utf8)
        XCTAssertEqual(OpenAICompatibleProvider.parseErrorMessage(data),
                       "login fail: Please carry the API secret key (1004)")
    }
}