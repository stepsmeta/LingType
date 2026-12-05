import AppKit
import SwiftUI
import CaptureKit

/// 专业标注编辑器窗口（对标 CleanShot Annotate）。
final class AnnotationEditorWindow {
    private let window: NSWindow
    private let document: AnnotationDocument
    private let model: EditorModel

    init(image: CGImage) {
        document = AnnotationDocument(image: image)
        model = EditorModel(document: document)
        let content = AnnotationEditorView(model: model)
        let hosting = NSHostingView(rootView: content)
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 720),
                          styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
        window.title = "LingType 标注"
        window.titlebarAppearsTransparent = true
        window.contentView = hosting
        window.center()
        window.isReleasedWhenClosed = false
    }

    func show() {
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

final class EditorModel: ObservableObject {
    let document: AnnotationDocument
    @Published var preview: Annotation?
    @Published var status: String = ""
    init(document: AnnotationDocument) { self.document = document }
}

struct AnnotationEditorView: View {
    @ObservedObject var model: EditorModel
    @ObservedObject var doc: AnnotationDocument
    @State private var dragStart: CGPoint?
    @State private var penPoints: [CGPoint] = []

    init(model: EditorModel) {
        self.model = model
        self.doc = model.document
    }

    private var displaySize: CGSize {
        let s = doc.size
        let scale = min(900 / s.width, 560 / s.height, 1)
        return CGSize(width: s.width * scale, height: s.height * scale)
    }
    private var scale: CGFloat { displaySize.width / doc.size.width }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            ScrollView([.horizontal, .vertical]) {
                canvas
                    .frame(width: displaySize.width, height: displaySize.height)
                    .padding(20)
            }
            .background(Color(nsColor: .windowBackgroundColor))
            Divider()
            bottomBar
        }
    }

    // MARK: 工具栏

    private var toolbar: some View {
        HStack(spacing: 6) {
            ForEach(AnnotationTool.allCases) { tool in
                Button {
                    doc.tool = tool
                } label: {
                    Image(systemName: tool.symbol)
                        .frame(width: 30, height: 26)
                        .background(doc.tool == tool ? Color.accentColor.opacity(0.25) : .clear,
                                    in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .help(tool.label)
            }
            Divider().frame(height: 22)
            ColorPicker("", selection: $doc.color).labelsHidden().frame(width: 30)
            Picker("", selection: $doc.lineWidth) {
                Text("细").tag(CGFloat(2))
                Text("中").tag(CGFloat(3))
                Text("粗").tag(CGFloat(6))
            }
            .frame(width: 70)
            Spacer()
            Button { doc.undo() } label: { Image(systemName: "arrow.uturn.backward") }
                .disabled(!doc.canUndo)
            Button { doc.redo() } label: { Image(systemName: "arrow.uturn.forward") }
                .disabled(!doc.canRedo)
        }
        .padding(10)
    }

    // MARK: 画布

    private var canvas: some View {
        ZStack(alignment: .topLeading) {
            Image(decorative: doc.baseImage, scale: 1)
                .resizable()
                .frame(width: displaySize.width, height: displaySize.height)

            // 马赛克/模糊：派生图按区域裁剪
            ForEach(doc.annotations.filter { $0.tool == .mosaic || $0.tool == .blur }) { a in
                derivedLayer(a)
            }
            if let p = model.preview, p.tool == .mosaic || p.tool == .blur {
                derivedLayer(p)
            }

            // 矢量标注
            Canvas { ctx, _ in
                for a in doc.annotations { drawVector(a, ctx: &ctx) }
                if let p = model.preview { drawVector(p, ctx: &ctx) }
            }
            .frame(width: displaySize.width, height: displaySize.height)
            .allowsHitTesting(false)

            // 文字标注
            ForEach(doc.annotations.filter { $0.tool == .text }) { a in
                Text(a.text)
                    .font(.system(size: a.fontSize * scale, weight: .semibold))
                    .foregroundStyle(a.color)
                    .position(x: a.start.x * scale, y: a.start.y * scale)
            }

            // 手势层
            Color.clear
                .contentShape(Rectangle())
                .gesture(dragGesture)
        }
        .frame(width: displaySize.width, height: displaySize.height)
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private func derivedLayer(_ a: Annotation) -> some View {
        let img = a.tool == .mosaic ? doc.pixelatedImage : doc.blurredImage
        let r = a.rect
        return Image(decorative: img, scale: 1)
            .resizable()
            .frame(width: displaySize.width, height: displaySize.height)
            .mask(alignment: .topLeading) {
                Rectangle()
                    .frame(width: r.width * scale, height: r.height * scale)
                    .offset(x: r.minX * scale, y: r.minY * scale)
            }
            .frame(width: displaySize.width, height: displaySize.height, alignment: .topLeading)
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let p = CGPoint(x: value.location.x / scale, y: value.location.y / scale)
                if dragStart == nil {
                    dragStart = CGPoint(x: value.startLocation.x / scale, y: value.startLocation.y / scale)
                    if doc.tool == .pen { penPoints = [p] }
                }
                guard let start = dragStart else { return }
                if doc.tool == .pen {
                    penPoints.append(p)
                    model.preview = Annotation(tool: .pen, start: start, color: doc.color,
                                               lineWidth: doc.lineWidth, points: penPoints)
                } else if doc.tool == .text || doc.tool == .counter || doc.tool == .select {
                    // 点击类工具在 onEnded 处理
                } else {
                    model.preview = Annotation(tool: doc.tool, start: start, end: p,
                                               color: doc.color, lineWidth: doc.lineWidth,
                                               number: doc.counter)
                }
            }
            .onEnded { value in
                let start = dragStart ?? CGPoint(x: value.startLocation.x / scale, y: value.startLocation.y / scale)
                let end = CGPoint(x: value.location.x / scale, y: value.location.y / scale)
                dragStart = nil
                model.preview = nil
                switch doc.tool {
                case .text:
                    promptText(at: start)
                case .counter:
                    doc.add(Annotation(tool: .counter, start: start, color: doc.color, number: doc.counter))
                case .pen:
                    if penPoints.count > 1 {
                        doc.add(Annotation(tool: .pen, start: start, color: doc.color,
                                           lineWidth: doc.lineWidth, points: penPoints))
                    }
                    penPoints = []
                case .select:
                    break
                case .crop:
                    let r = CGRect(x: min(start.x, end.x), y: min(start.y, end.y),
                                   width: abs(end.x - start.x), height: abs(end.y - start.y))
                    if r.width > 4 && r.height > 4 { doc.cropRect = r; model.status = "裁剪区域已设定（导出时生效）" }
                default:
                    if abs(end.x - start.x) > 2 || abs(end.y - start.y) > 2 {
                        doc.add(Annotation(tool: doc.tool, start: start, end: end,
                                           color: doc.color, lineWidth: doc.lineWidth, number: doc.counter))
                    }
                }
            }
    }

    private func promptText(at point: CGPoint) {
        let alert = NSAlert()
        alert.messageText = "添加文字标注"
        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        if alert.runModal() == .alertFirstButtonReturn, !field.stringValue.isEmpty {
            doc.add(Annotation(tool: .text, start: point, color: doc.color,
                               text: field.stringValue, fontSize: 18))
        }
    }

    // MARK: 矢量绘制

    private func drawVector(_ a: Annotation, ctx: inout GraphicsContext) {
        let s = scale
        let color = a.color
        let lw = a.lineWidth * s
        func pt(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * s, y: p.y * s) }
        switch a.tool {
        case .arrow:
            let start = pt(a.start), end = pt(a.end)
            var path = Path()
            path.move(to: start); path.addLine(to: end)
            ctx.stroke(path, with: .color(color), lineWidth: lw)
            let angle = atan2(end.y - start.y, end.x - start.x)
            let len: CGFloat = 12 * s
            var head = Path()
            head.move(to: end)
            head.addLine(to: CGPoint(x: end.x - len * cos(angle - .pi / 6), y: end.y - len * sin(angle - .pi / 6)))
            head.move(to: end)
            head.addLine(to: CGPoint(x: end.x - len * cos(angle + .pi / 6), y: end.y - len * sin(angle + .pi / 6)))
            ctx.stroke(head, with: .color(color), lineWidth: lw)
        case .rect:
            let r = a.rect
            ctx.stroke(Path(CGRect(x: r.minX * s, y: r.minY * s, width: r.width * s, height: r.height * s)),
                       with: .color(color), lineWidth: lw)
        case .ellipse:
            let r = a.rect
            ctx.stroke(Path(ellipseIn: CGRect(x: r.minX * s, y: r.minY * s, width: r.width * s, height: r.height * s)),
                       with: .color(color), lineWidth: lw)
        case .line:
            var path = Path(); path.move(to: pt(a.start)); path.addLine(to: pt(a.end))
            ctx.stroke(path, with: .color(color), lineWidth: lw)
        case .highlight:
            let r = a.rect
            ctx.fill(Path(CGRect(x: r.minX * s, y: r.minY * s, width: r.width * s, height: r.height * s)),
                     with: .color(color.opacity(0.35)))
        case .counter:
            let c = pt(a.start); let radius: CGFloat = 12 * s
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)),
                     with: .color(color))
            ctx.draw(Text("\(a.number)").font(.system(size: 14 * s, weight: .bold)).foregroundColor(.white),
                     at: c)
        case .pen:
            guard a.points.count > 1 else { return }
            var path = Path()
            path.move(to: pt(a.points[0]))
            for p in a.points.dropFirst() { path.addLine(to: pt(p)) }
            ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))
        default:
            break
        }
    }

    // MARK: 底栏

    private var bottomBar: some View {
        HStack {
            Text(model.status).font(.caption).foregroundStyle(.secondary)
            Spacer()
            Button("OCR 提取") { runOCR() }
            Button("复制") { exportAndCopy() }
            Button("保存…") { exportAndSave() }
            Button("贴图") { pin() }
        }
        .padding(10)
    }

    // MARK: 导出

    private var exportContent: some View {
        ZStack(alignment: .topLeading) {
            Image(decorative: doc.baseImage, scale: 1)
                .resizable().frame(width: displaySize.width, height: displaySize.height)
            ForEach(doc.annotations.filter { $0.tool == .mosaic || $0.tool == .blur }) { a in derivedLayer(a) }
            Canvas { ctx, _ in for a in doc.annotations { drawVector(a, ctx: &ctx) } }
                .frame(width: displaySize.width, height: displaySize.height)
            ForEach(doc.annotations.filter { $0.tool == .text }) { a in
                Text(a.text).font(.system(size: a.fontSize * scale, weight: .semibold))
                    .foregroundStyle(a.color).position(x: a.start.x * scale, y: a.start.y * scale)
            }
        }
        .frame(width: displaySize.width, height: displaySize.height)
    }

    private func renderImage() -> CGImage? {
        let renderer = ImageRenderer(content: exportContent)
        renderer.scale = 2
        guard var cg = renderer.cgImage else { return nil }
        // 裁剪真正生效：cropRect 为底图像素坐标，渲染分辨率为 display×2
        if let crop = doc.cropRect {
            let f = scale * 2
            let pixelRect = CGRect(x: crop.minX * f, y: crop.minY * f,
                                   width: crop.width * f, height: crop.height * f)
            if let cropped = cg.cropping(to: pixelRect) { cg = cropped }
        }
        return cg
    }

    private func exportAndCopy() {
        guard let cg = renderImage() else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))])
        model.status = "已复制到剪贴板"
    }

    private func exportAndSave() {
        guard let cg = renderImage() else { return }
        let save = NSSavePanel()
        save.allowedContentTypes = [.png]
        save.nameFieldStringValue = "LingType-\(Int(Date().timeIntervalSince1970)).png"
        if save.runModal() == .OK, let url = save.url {
            let rep = NSBitmapImageRep(cgImage: cg)
            try? rep.representation(using: .png, properties: [:])?.write(to: url)
            model.status = "已保存"
        }
    }

    private func runOCR() {
        Task {
            let lines = (try? await Capture.recognizeText(in: doc.baseImage)) ?? []
            let text = lines.joined(separator: "\n")
            await MainActor.run {
                if text.isEmpty { model.status = "未识别到文字" }
                else {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    model.status = "OCR 已复制 \(lines.count) 行"
                }
            }
        }
    }

    private func pin() {
        guard let cg = renderImage() else { return }
        let img = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        let panel = NSPanel(contentRect: NSRect(x: 200, y: 200, width: min(400, img.size.width / 2),
                                                height: min(300, img.size.height / 2)),
                            styleMask: [.borderless, .nonactivatingPanel, .resizable],
                            backing: .buffered, defer: false)
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.contentView = NSHostingView(rootView:
            Image(nsImage: img).resizable().scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 6)))
        panel.orderFront(nil)
        model.status = "已贴图（可拖动）"
        // 保持引用避免释放
        PinnedPanelRetainer.shared.panels.append(panel)
    }
}

/// 保持贴图窗口引用。
final class PinnedPanelRetainer {
    static let shared = PinnedPanelRetainer()
    var panels: [NSPanel] = []
}