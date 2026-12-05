import XCTest
@testable import VoiceKit

final class TextPolishTests: XCTestCase {
    func testCJKLatinSpacing() {
        XCTAssertEqual(TextPolish.normalizeCJKSpacing("你好world"), "你好 world")
        XCTAssertEqual(TextPolish.normalizeCJKSpacing("world你好"), "world 你好")
        XCTAssertEqual(TextPolish.normalizeCJKSpacing("用GPT4很好"), "用 GPT4 很好")
    }

    func testNoDoubleSpacing() {
        XCTAssertEqual(TextPolish.normalizeCJKSpacing("你好  world"), "你好 world")
    }

    func testPunctuationUntouched() {
        XCTAssertEqual(TextPolish.normalizeCJKSpacing("你好，world。"), "你好，world。")
    }

    func testVoiceModeDefaults() {
        let modes = VoiceMode.defaults
        XCTAssertFalse(modes.isEmpty)
        XCTAssertEqual(modes.first?.id, "default")
        XCTAssertTrue(modes.contains { $0.id == "formal" })
    }
}