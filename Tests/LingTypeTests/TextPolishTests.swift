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

    func testStripFillers() {
        XCTAssertEqual(TextPolish.stripFillers("嗯我觉得呃这个方案可以"), "我觉得这个方案可以")
        XCTAssertEqual(TextPolish.stripFillers("就是说然后就是我们要上线"), "我们要上线")
        XCTAssertEqual(TextPolish.stripFillers("emmm 好吧 um 继续"), "好吧 继续")
        XCTAssertEqual(TextPolish.stripFillers("那个，开始吧"), "开始吧")
    }

    func testVoiceModeDefaults() {
        let modes = VoiceMode.defaults
        XCTAssertFalse(modes.isEmpty)
        XCTAssertEqual(modes.first?.id, "default")
        XCTAssertTrue(modes.contains { $0.id == "formal" })
    }
}