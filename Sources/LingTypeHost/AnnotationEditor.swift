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

/// 内联文字编辑草稿（existingID 为 nil 表示新建）。
private struct TextDraft {
    var existingID: UUID?
    var point: CGPoint
    var text: String
    var fontSize: CGFloat
    var color: Color
    var bold: Bool
    var background: Bool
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
    /// 内联文字编辑草稿：点击画布即出现文本框（所见即所得定位），commit 时才写回文档。
    @State private var draft: TextDraft?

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
            if doc.tool == .text || draft != nil {
                Divider()
                textStyleBar
            }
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
        .onChange(of: doc.tool) { _ in commitDraft() }
    }

    // MARK: 工具栏

    private var toolbar: some View {
        HStack(spacing: 4) {
            ForEach(Array(AnnotationTool.allCases.enumerated()), id: \.element.id) { index, tool in
                if index == 2 || index == 7 || index == 10 {
                    Divider().frame(height: 20).padding(.horizontal, 4)
                }
                Button {
                    doc.tool = tool
                } label: {
                    Image(systemName: tool.symbol)
                        .font(.callout)
                        .imageScale(.medium)
                        .foregroundStyle(doc.tool == tool ? Color.accentColor : .primary)
                        .frame(width: 30, height: 26)
                        .background(doc.tool == tool ? Color.accentColor.opacity(0.2) : .clear,
                                    in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .help(tool.label)
            }
            Divider().frame(height: 20).padding(.horizontal, 4)
            ColorPicker("", selection: $doc.color).labelsHidden().frame(width: 30)
            Picker("", selection: $doc.lineWidth) {
                Text("细").tag(CGFloat(2))
                Text("中").tag(CGFloat(3))
                Text("粗").tag(CGFloat(6))
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 100)
            Spacer()
            Button { doc.undo() } label: { Image(systemName: "arrow.uturn.backward") }
                .buttonStyle(.borderless)
                .disabled(!doc.canUndo)
                .help("撤销")
            Button { doc.redo() } label: { Image(systemName: "arrow.uturn.forward") }
                .buttonStyle(.borderless)
                .disabled(!doc.canRedo)
                .help("重做")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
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

            // 文字标注（正在编辑的那条由内联文本框呈现，避免重影）
            ForEach(doc.annotations.filter { $0.tool == .text && $0.id != draft?.existingID }) { a in
                textLabel(a)
            }

            // 手势层
            Color.clear
                .contentShape(Rectangle())
                .gesture(dragGesture)
                .simultaneousGesture(doubleTapGesture)

            // 内联可编辑文本框：置于手势层之上，点击即聚焦、光标置末尾、所见即所得
            if let d = draft {
                InlineTextEditor(text: Binding(get: { draft?.text ?? "" },
                                               set: { draft?.text = $0 }),
                                 font: NSFont.systemFont(ofSize: d.fontSize * scale,
                                                         weight: d.bold ? .bold : .regular),
                                 color: NSColor(d.color),
                                 onCommit: { commitDraft() },
                                 onCancel: { cancelDraft() })
                    .fixedSize()
                    .padding(d.background ? 4 * scale : 2 * scale)
                    .background(d.background ? Color.white.opacity(0.9) : Color.black.opacity(0.05),
                                in: RoundedRectangle(cornerRadius: 3 * scale))
                    .overlay(RoundedRectangle(cornerRadius: 3 * scale).stroke(Color.accentColor, lineWidth: 1))
                    .offset(x: d.point.x * scale, y: d.point.y * scale)
            }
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
                    if let hit = hitText(at: start) {
                        if draft?.existingID == hit.id { commitDraft() }
                        else { commitDraft(); beginEdit(hit) }
                    } else {
                        commitDraft()
                        beginNew(at: start)
                    }
                case .counter:
                    doc.add(Annotation(tool: .counter, start: start, color: doc.color, number: doc.counter))
                case .pen:
                    if penPoints.count > 1 {
                        doc.add(Annotation(tool: .pen, start: start, color: doc.color,
                                           lineWidth: doc.lineWidth, points: penPoints))
                    }
                    penPoints = []
                case .select:
                    break   // 双击编辑由 doubleTapGesture 处理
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

    // MARK: 内联文字编辑

    private var doubleTapGesture: some Gesture {
        SpatialTapGesture(count: 2).onEnded { value in
            let p = CGPoint(x: value.location.x / scale, y: value.location.y / scale)
            if let hit = hitText(at: p) { commitDraft(); beginEdit(hit) }
        }
    }

    private func beginNew(at point: CGPoint) {
        draft = TextDraft(existingID: nil, point: point, text: "",
                          fontSize: doc.textFontSize, color: doc.color,
                          bold: doc.textBold, background: doc.textBackground)
    }

    private func beginEdit(_ a: Annotation) {
        draft = TextDraft(existingID: a.id, point: a.start, text: a.text,
                          fontSize: a.fontSize, color: a.color,
                          bold: a.bold, background: a.background)
    }

    private func commitDraft() {
        guard let d = draft else { return }
        draft = nil
        let trimmed = d.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let id = d.existingID {
            if trimmed.isEmpty {
                doc.remove(id)
            } else {
                doc.update(id) {
                    $0.text = d.text; $0.start = d.point; $0.fontSize = d.fontSize
                    $0.color = d.color; $0.bold = d.bold; $0.background = d.background
                }
            }
        } else if !trimmed.isEmpty {
            doc.add(Annotation(tool: .text, start: d.point, color: d.color, text: d.text,
                               fontSize: d.fontSize, bold: d.bold, background: d.background))
        }
    }

    private func cancelDraft() { draft = nil }   // 新建丢弃；已有恢复原样（未写回）

    private func deleteEditing() {
        guard let id = draft?.existingID else { return }
        draft = nil
        doc.remove(id)
    }

    /// 文本框左上角锚定点击点；命中检测用真实字体度量。
    private func textSize(_ a: Annotation) -> CGSize {
        let font = NSFont.systemFont(ofSize: a.fontSize, weight: a.bold ? .bold : .regular)
        let s = (a.text as NSString).size(withAttributes: [.font: font])
        let pad: CGFloat = a.background ? 8 : 0
        return CGSize(width: max(s.width, 8) + pad, height: s.height + pad)
    }

    private func hitText(at p: CGPoint) -> Annotation? {
        for a in doc.annotations where a.tool == .text {
            let s = textSize(a)
            let r = CGRect(x: a.start.x, y: a.start.y, width: s.width, height: s.height)
            if r.insetBy(dx: -4, dy: -4).contains(p) { return a }
        }
        return nil
    }

    /// 静态文字渲染（画布与导出共用，保证所见即所得）。
    private func textLabel(_ a: Annotation) -> some View {
        Text(a.text)
            .font(.system(size: a.fontSize * scale, weight: a.bold ? .bold : .regular))
            .foregroundStyle(a.color)
            .padding(a.background ? 4 * scale : 0)
            .background(a.background ? Color.white.opacity(0.9) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 3 * scale))
            .fixedSize()
            .offset(x: a.start.x * scale, y: a.start.y * scale)
    }

    // MARK: 文字样式条

    private var fontSizeBinding: Binding<CGFloat> {
        Binding(get: { draft?.fontSize ?? doc.textFontSize },
                set: { v in if draft != nil { draft?.fontSize = v } else { doc.textFontSize = v } })
    }
    private var textColorBinding: Binding<Color> {
        Binding(get: { draft?.color ?? doc.color },
                set: { v in if draft != nil { draft?.color = v } else { doc.color = v } })
    }
    private var boldBinding: Binding<Bool> {
        Binding(get: { draft?.bold ?? doc.textBold },
                set: { v in if draft != nil { draft?.bold = v } else { doc.textBold = v } })
    }
    private var backgroundBinding: Binding<Bool> {
        Binding(get: { draft?.background ?? doc.textBackground },
                set: { v in if draft != nil { draft?.background = v } else { doc.textBackground = v } })
    }

    private var textStyleBar: some View {
        HStack(spacing: 12) {
            Text("文字")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Stepper(value: fontSizeBinding, in: 8...96, step: 2) {
                Text("\(Int(draft?.fontSize ?? doc.textFontSize)) pt")
                    .font(.callout.monospacedDigit())
                    .frame(width: 44, alignment: .leading)
            }
            .controlSize(.small)
            Divider().frame(height: 18)
            ColorPicker("", selection: textColorBinding).labelsHidden().frame(width: 30)
            Toggle(isOn: boldBinding) { Text("B").bold() }
                .toggleStyle(.button)
                .controlSize(.small)
                .help("加粗")
            Toggle(isOn: backgroundBinding) { Text("背景") }
                .toggleStyle(.button)
                .controlSize(.small)
                .help("文字底色")
            if draft?.existingID != nil {
                Button(role: .destructive) { deleteEditing() } label: {
                    Label("删除", systemImage: "trash")
                }
                .buttonStyle(.borderless)
                .font(.callout)
            }
            Spacer()
            Text(draft == nil ? "点击画布任意位置输入文字" : "↵ 完成 · Esc 取消")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.thinMaterial)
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
        HStack(spacing: 8) {
            Text(model.status)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            Button { runOCR() } label: { Label("OCR 提取", systemImage: "text.viewfinder") }
            Button { exportAndCopy() } label: { Label("复制", systemImage: "doc.on.doc") }
            Button { exportAndSave() } label: { Label("保存…", systemImage: "square.and.arrow.down") }
            Button { pin() } label: { Label("贴图", systemImage: "pin") }
        }
        .buttonStyle(.bordered)
        .font(.callout)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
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
                textLabel(a)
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

/// 内联文字编辑器：NSTextField 承载，聚焦时光标置末尾（而非全选替换），
///  提交 / 取消，宽度随内容自适应。
private struct InlineTextEditor: NSViewRepresentable {
    @Binding var text: String
    var font: NSFont
    var color: NSColor
    var onCommit: () -> Void
    var onCancel: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSTextField {
        let field = EndCaretTextField()
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.placeholderString = "输入文字…"
        field.font = font
        field.textColor = color
        field.stringValue = text
        field.delegate = context.coordinator
        DispatchQueue.main.async { field.window?.makeFirstResponder(field) }
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        if nsView.stringValue != text { nsView.stringValue = text }
        nsView.font = font
        nsView.textColor = color
        nsView.invalidateIntrinsicContentSize()
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        let parent: InlineTextEditor
        init(_ parent: InlineTextEditor) { self.parent = parent }
        func controlTextDidChange(_ obj: Notification) {
            guard let field = obj.object as? NSTextField else { return }
            parent.text = field.stringValue
            field.invalidateIntrinsicContentSize()
        }
        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            if selector == #selector(NSResponder.insertNewline(_:)) { parent.onCommit(); return true }
            if selector == #selector(NSResponder.cancelOperation(_:)) { parent.onCancel(); return true }
            return false
        }
    }
}

/// 成为第一响应者时把光标放到末尾，避免「一输入就替换原文」。
private final class EndCaretTextField: NSTextField {
    override func becomeFirstResponder() -> Bool {
        let ok = super.becomeFirstResponder()
        if ok, let editor = currentEditor() {
            editor.selectedRange = NSRange(location: (stringValue as NSString).length, length: 0)
        }
        return ok
    }
    override var intrinsicContentSize: NSSize {
        guard let cell = cell else { return super.intrinsicContentSize }
        var s = cell.cellSize(forBounds: NSRect(x: 0, y: 0,
                                                width: CGFloat.greatestFiniteMagnitude,
                                                height: CGFloat.greatestFiniteMagnitude))
        s.width += 8
        s.height += 4
        return s
    }
}