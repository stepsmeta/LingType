import XCTest
import CoreGraphics
@testable import CaptureKit

final class AnnotationTests: XCTestCase {
    private func makeImage(_ w: Int, _ h: Int) -> CGImage {
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage()!
    }

    func testDerivedImagesValid() {
        let doc = AnnotationDocument(image: makeImage(200, 100))
        XCTAssertEqual(doc.pixelatedImage.width, 200)
        XCTAssertEqual(doc.blurredImage.width, 200)
        XCTAssertEqual(doc.size, CGSize(width: 200, height: 100))
    }

    func testUndoRedo() {
        let doc = AnnotationDocument(image: makeImage(100, 100))
        XCTAssertFalse(doc.canUndo)
        doc.add(Annotation(tool: .rect, start: .zero, end: CGPoint(x: 50, y: 50)))
        XCTAssertEqual(doc.annotations.count, 1)
        XCTAssertTrue(doc.canUndo)
        doc.undo()
        XCTAssertEqual(doc.annotations.count, 0)
        XCTAssertTrue(doc.canRedo)
        doc.redo()
        XCTAssertEqual(doc.annotations.count, 1)
    }

    func testCounterIncrements() {
        let doc = AnnotationDocument(image: makeImage(100, 100))
        doc.add(Annotation(tool: .counter, start: CGPoint(x: 10, y: 10), number: doc.counter))
        XCTAssertEqual(doc.counter, 2)
        doc.add(Annotation(tool: .counter, start: CGPoint(x: 30, y: 30), number: doc.counter))
        XCTAssertEqual(doc.counter, 3)
        XCTAssertEqual(doc.annotations.last?.number, 2)
    }

    func testRectGeometry() {
        let a = Annotation(tool: .rect, start: CGPoint(x: 50, y: 60), end: CGPoint(x: 10, y: 20))
        XCTAssertEqual(a.rect, CGRect(x: 10, y: 20, width: 40, height: 40))
    }
}