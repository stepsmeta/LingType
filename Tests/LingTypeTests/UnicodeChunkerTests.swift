import XCTest
@testable import VoiceKit

final class UnicodeChunkerTests: XCTestCase {
    func testASCIIChunks() {
        let text = String(repeating: "a", count: 45)
        let chunks = UnicodeChunker.chunks(for: text, limit: 20)
        XCTAssertEqual(chunks.map(\.utf16.count), [20, 20, 5])
        XCTAssertEqual(chunks.joined(), text)
    }

    func testChineseChunks() {
        let text = String(repeating: "你", count: 25)
        let chunks = UnicodeChunker.chunks(for: text, limit: 20)
        XCTAssertEqual(chunks.map(\.utf16.count), [20, 5])
        XCTAssertEqual(chunks.joined(), text)
    }

    func testSurrogatePairsNeverSplit() {
        // emoji 每个占 2 个 UTF-16 单元；limit=5 时每块最多 2 个 emoji（4 单元）
        let text = String(repeating: "😀", count: 7)
        let chunks = UnicodeChunker.chunks(for: text, limit: 5)
        XCTAssertEqual(chunks.joined(), text)
        for chunk in chunks {
            XCTAssertLessThanOrEqual(chunk.utf16.count, 5)
            // 每块必须是合法完整标量序列（不劈 surrogate）
            XCTAssertNil(chunk.unicodeScalars.first { $0.value >= 0xD800 && $0.value <= 0xDFFF })
        }
    }

    func testMixedContentRoundTrip() {
        let text = "你好world😀，LingType 输入法测试🚀ok"
        let chunks = UnicodeChunker.chunks(for: text, limit: 20)
        XCTAssertEqual(chunks.joined(), text)
        for chunk in chunks where chunk.utf16.count > 20 {
            // 超限块只能是单个字素簇
            XCTAssertEqual(chunk.count, 1)
        }
    }

    func testEmpty() {
        XCTAssertEqual(UnicodeChunker.chunks(for: ""), [])
    }
}