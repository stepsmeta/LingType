import XCTest
@testable import LingTypeEngine

final class PinyinEngineTests: XCTestCase {
    func testSegmentFullPinyin() {
        XCTAssertEqual(PinyinSyllables.segment("nihao"), ["ni", "hao"])
        XCTAssertEqual(PinyinSyllables.segment("women"), ["wo", "men"])
        XCTAssertEqual(PinyinSyllables.segment("zhongwen"), ["zhong", "wen"])
    }

    func testSegmentInitials() {
        // 简拼：声母序列
        let s = PinyinSyllables.segment("bj")
        XCTAssertNotNil(s)
    }

    func testDictionaryParsing() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("test.dict.yaml")
        let content = """
        # Rime dictionary
        ---
        name: test
        ...
        你好\tni hao\t100
        我们\two men\t90
        北京\tbei jing\t80
        """
        try content.write(to: tmp, atomically: true, encoding: .utf8)
        let dict = PinyinDictionary()
        dict.load(file: tmp)
        dict.sortEntries()
        XCTAssertEqual(dict.count, 3)
        XCTAssertEqual(dict.byPinyin["nihao"]?.first?.text, "你好")
        XCTAssertEqual(dict.byInitials["bj"]?.first?.text, "北京")
    }

    func testEngineCandidates() {
        let engine = PinyinEngine()
        let candidates = engine.candidates(forPinyin: "nihao").map(\.text)
        XCTAssertTrue(candidates.contains("你好"), "candidates: \(candidates)")
    }

    func testEngineWholeSentence() {
        let engine = PinyinEngine()
        let candidates = engine.candidates(forPinyin: "women").map(\.text)
        XCTAssertTrue(candidates.contains("我们"), "candidates: \(candidates)")
    }
}