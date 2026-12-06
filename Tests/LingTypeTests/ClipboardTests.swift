import XCTest
import AppKit
@testable import ClipboardKit
@testable import LingTypeCore

final class ClipboardTests: XCTestCase {
    func testEntrySignatureDedup() {
        let a = ClipboardEntry(kind: .text, text: "hello")
        let b = ClipboardEntry(kind: .text, text: "hello", date: Date().addingTimeInterval(10))
        XCTAssertEqual(a.signature, b.signature)

        let img1 = ClipboardEntry(kind: .image, text: "", imageFileName: "x.png")
        let img2 = ClipboardEntry(kind: .image, text: "", imageFileName: "y.png")
        XCTAssertNotEqual(img1.signature, img2.signature)
    }

    func testDisplayText() {
        XCTAssertEqual(ClipboardEntry(kind: .text, text: "hi").displayText, "hi")
        XCTAssertEqual(ClipboardEntry(kind: .image, text: "").displayText, "[图片]")
        XCTAssertEqual(ClipboardEntry(kind: .file, text: "", filePaths: ["/tmp/a.txt"]).displayText, "a.txt")
    }

    func testPrivacySkip() {
        XCTAssertTrue(PrivacyPasteboardType.shouldSkip(types: [.string, PrivacyPasteboardType.concealed]))
        XCTAssertTrue(PrivacyPasteboardType.shouldSkip(types: [PrivacyPasteboardType.remote]))
        XCTAssertFalse(PrivacyPasteboardType.shouldSkip(types: [.string, .png]))
    }

    func testCodableRoundTrip() throws {
        let entry = ClipboardEntry(kind: .file, text: "", filePaths: ["/a", "/b"],
                                   sourceApp: "com.test", pinned: true)
        let data = try JSONEncoder().encode([entry])
        let decoded = try JSONDecoder().decode([ClipboardEntry].self, from: data)
        XCTAssertEqual(decoded.first?.pinned, true)
        XCTAssertEqual(decoded.first?.filePaths.count, 2)
    }
}