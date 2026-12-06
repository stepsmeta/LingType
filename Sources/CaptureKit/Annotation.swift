import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

/// 标注工具类型（对标 CleanShot X 工具集）。
public enum AnnotationTool: String, CaseIterable, Identifiable {
    case select, crop, arrow, rect, ellipse, line, text, mosaic, blur, highlight, counter, pen
    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .select: return "选择"
        case .crop: return "裁剪"
        case .arrow: return "箭头"
        case .rect: return "矩形"
        case .ellipse: return "椭圆"
        case .line: return "直线"
        case .text: return "文字"
        case .mosaic: return "马赛克"
        case .blur: return "模糊"
        case .highlight: return "高亮"
        case .counter: return "序号"
        case .pen: return "画笔"
        }
    }
    public var symbol: String {
        switch self {
        case .select: return "cursorarrow"
        case .crop: return "crop"
        case .arrow: return "arrow.up.right"
        case .rect: return "rectangle"
        case .ellipse: return "circle"
        case .line: return "line.diagonal"
        case .text: return "textformat"
        case .mosaic: return "squareshape.split.3x3"
        case .blur: return "drop"
        case .highlight: return "highlighter"
        case .counter: return "number"
        case .pen: return "pencil.tip"
        }
    }
}

/// 单个标注元素（矢量，可撤销/重做/再编辑）。
public struct Annotation: Identifiable {
    public let id = UUID()
    public var tool: AnnotationTool
    public var start: CGPoint
    public var end: CGPoint
    public var color: Color
    public var lineWidth: CGFloat
    public var text: String
    public var fontSize: CGFloat
    public var bold: Bool
    public var background: Bool
    public var number: Int
    public var points: [CGPoint]   // pen 自由路径

    public init(tool: AnnotationTool, start: CGPoint, end: CGPoint = .zero,
                color: Color = .red, lineWidth: CGFloat = 3, text: String = "",
                fontSize: CGFloat = 18, bold: Bool = false, background: Bool = false,
                number: Int = 1, points: [CGPoint] = []) {
        self.tool = tool
        self.start = start
        self.end = end == .zero ? start : end
        self.color = color
        self.lineWidth = lineWidth
        self.text = text
        self.fontSize = fontSize
        self.bold = bold
        self.background = background
        self.number = number
        self.points = points
    }

    public var rect: CGRect {
        CGRect(x: min(start.x, end.x), y: min(start.y, end.y),
               width: abs(end.x - start.x), height: abs(end.y - start.y))
    }
}

/// 标注文档：底图 + 派生图（马赛克/模糊）+ 元素栈 + 撤销重做。
public final class AnnotationDocument: ObservableObject {
    @Published public var annotations: [Annotation] = []
    @Published public var tool: AnnotationTool = .arrow
    @Published public var color: Color = .red
    @Published public var lineWidth: CGFloat = 3
    @Published public var counter: Int = 1
    // 文字工具默认样式（新建文本框时套用）
    @Published public var textFontSize: CGFloat = 20
    @Published public var textBold: Bool = false
    @Published public var textBackground: Bool = false

    public let baseImage: CGImage
    public let pixelatedImage: CGImage
    public let blurredImage: CGImage
    public var cropRect: CGRect?

    private var undoStack: [[Annotation]] = []
    private var redoStack: [[Annotation]] = []

    public init(image: CGImage) {
        baseImage = image
        pixelatedImage = Self.pixelate(image)
        blurredImage = Self.blur(image)
    }

    public var size: CGSize { CGSize(width: baseImage.width, height: baseImage.height) }

    public func snapshot() {
        undoStack.append(annotations)
        redoStack.removeAll()
        if undoStack.count > 100 { undoStack.removeFirst() }
    }

    public func add(_ annotation: Annotation) {
        snapshot()
        annotations.append(annotation)
        if annotation.tool == .counter { counter += 1 }
    }

    /// 就地更新已有元素（带撤销快照）。
    public func update(_ id: UUID, _ mutate: (inout Annotation) -> Void) {
        guard let idx = annotations.firstIndex(where: { $0.id == id }) else { return }
        snapshot()
        mutate(&annotations[idx])
    }

    /// 删除元素（带撤销快照）。
    public func remove(_ id: UUID) {
        guard annotations.contains(where: { $0.id == id }) else { return }
        snapshot()
        annotations.removeAll { $0.id == id }
    }

    public func undo() {
        guard let last = undoStack.popLast() else { return }
        redoStack.append(annotations)
        annotations = last
    }

    public func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(annotations)
        annotations = next
    }

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    // MARK: - 派生图（CoreImage，马赛克随机化防还原）

    static func pixelate(_ image: CGImage) -> CGImage {
        let ci = CIImage(cgImage: image)
        let filter = CIFilter.pixellate()
        filter.inputImage = ci
        filter.scale = Float(max(12, min(image.width, image.height) / 40))
        filter.center = CGPoint(x: Int.random(in: 0...8), y: Int.random(in: 0...8))
        guard let out = filter.outputImage,
              let cg = CIContext().createCGImage(out, from: ci.extent) else { return image }
        return cg
    }

    static func blur(_ image: CGImage) -> CGImage {
        let ci = CIImage(cgImage: image)
        let filter = CIFilter.gaussianBlur()
        filter.inputImage = ci.clampedToExtent()
        filter.radius = 14
        guard let out = filter.outputImage,
              let cg = CIContext().createCGImage(out, from: ci.extent) else { return image }
        return cg
    }
}