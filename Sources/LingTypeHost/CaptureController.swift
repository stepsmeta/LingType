import AppKit
import SwiftUI
import CaptureKit

/// 截图编排：区域选择 → SCK 截图 → Quick Access 浮条（复制/OCR/保存）。
final class CaptureController {
    private var selectionPanel: RegionSelectionPanel?
    private var quickAccess: QuickAccessPanel?
    private var editor: AnnotationEditorWindow?
    private var didRequestScreenPermission = false

    func captureRegion() {
        // 屏幕录制权限：每次启动最多请求一次，避免反复弹窗。
        // 授权持久性依赖稳定签名身份（见 install.sh 使用 Apple Development 证书）。
        if !CGPreflightScreenCaptureAccess() && !didRequestScreenPermission {
            didRequestScreenPermission = true
            CGRequestScreenCaptureAccess()
        }
        let panel = RegionSelectionPanel { [weak self] rect in
            self?.selectionPanel = nil
            guard let rect else { return }
            Task { await self?.performCapture(rect: rect) }
        }
        selectionPanel = panel
        panel.show()
    }

    private func performCapture(rect: CGRect) async {
        do {
            let (full, frame) = try await Capture.captureScreen(
                containing: CGPoint(x: rect.midX, y: rect.midY))
            guard let image = Capture.crop(full, frame: frame, to: rect)
                ?? full.cropping(to: CGRect(x: 0, y: 0, width: full.width, height: full.height))
            else { throw CaptureError.noDisplay }
            NSLog("LingType capture rect=\(rect) full=\(full.width)x\(full.height) cropped=\(image.width)x\(image.height)")
            await MainActor.run {
                let editor = AnnotationEditorWindow(image: image)
                self.editor = editor
                editor.show()
            }
        } catch {
            NSLog("LingType capture error: \(error)")
            await MainActor.run {
                let n = NSUserNotification()
                n.title = "截图失败"
                n.informativeText = error.localizedDescription
                NSUserNotificationCenter.default.deliver(n)
            }
        }
    }
}

// MARK: - 区域选择

final class RegionSelectionPanel {
    private let panel: NSPanel
    private let onSelect: (CGRect?) -> Void

    init(onSelect: @escaping (CGRect?) -> Void) {
        self.onSelect = onSelect
        let screen = NSScreen.main ?? NSScreen.screens[0]
        panel = NSPanel(contentRect: screen.frame,
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        panel.level = .screenSaver
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.ignoresMouseEvents = false
        let view = RegionSelectionView(frame: NSRect(origin: .zero, size: screen.frame.size))
        view.onComplete = { [weak self] windowRect in
            self?.panel.orderOut(nil)
            guard let windowRect else { self?.onSelect(nil); return }
            // 窗口坐标（左下原点）→ 全局 CG 坐标（左上原点）
            let globalNS = NSRect(x: screen.frame.origin.x + windowRect.origin.x,
                                  y: screen.frame.origin.y + windowRect.origin.y,
                                  width: windowRect.width, height: windowRect.height)
            let primaryHeight = (NSScreen.screens.first { $0.frame.origin == .zero } ?? screen).frame.height
            let cgRect = CGRect(x: globalNS.origin.x,
                                y: primaryHeight - globalNS.origin.y - globalNS.height,
                                width: globalNS.width, height: globalNS.height)
            self?.onSelect(cgRect)
        }
        panel.contentView = view
    }

    func show() {
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

final class RegionSelectionView: NSView {
    var onComplete: ((CGRect?) -> Void)?
    private var startPoint: NSPoint?
    private var currentRect: NSRect?

    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        startPoint = convert(event.locationInWindow, from: nil)
        currentRect = nil
        needsDisplay = true
    }
    override func mouseDragged(with event: NSEvent) {
        guard let start = startPoint else { return }
        let p = convert(event.locationInWindow, from: nil)
        currentRect = NSRect(x: min(start.x, p.x), y: min(start.y, p.y),
                             width: abs(p.x - start.x), height: abs(p.y - start.y))
        needsDisplay = true
    }
    override func mouseUp(with event: NSEvent) {
        let rect = currentRect
        startPoint = nil
        currentRect = nil
        onComplete?(rect != nil && rect!.width > 4 && rect!.height > 4 ? rect : nil)
    }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onComplete?(nil) } // esc
    }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.25).setFill()
        dirtyRect.fill()
        if let rect = currentRect {
            NSColor.clear.setFill()
            rect.fill(using: .copy)
            NSColor.systemBlue.setStroke()
            let path = NSBezierPath(rect: rect)
            path.lineWidth = 2
            path.stroke()
        }
    }
}

// MARK: - Quick Access 浮条

final class QuickAccessPanel {
    private let panel: FloatingPanel
    private let image: CGImage
    private var dismissTask: DispatchWorkItem?

    init(image: CGImage) {
        self.image = image
        panel = FloatingPanel(width: 300, height: 200, allowsKey: false)
        panel.level = .screenSaver
        let nsImage = NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
        panel.contentView = NSHostingView(rootView: QuickAccessView(
            image: nsImage,
            onCopy: { [weak self] in self?.copyImage(); self?.hide() },
            onOCR: { [weak self] in self?.runOCR() },
            onSave: { [weak self] in self?.saveImage(); self?.hide() },
            onClose: { [weak self] in self?.hide() }))
    }

    func show() {
        guard let screen = NSScreen.main else { return }
        let f = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(x: f.maxX - 320, y: f.minY + 20))
        panel.orderFront(nil)
        let task = DispatchWorkItem { [weak self] in self?.hide() }
        dismissTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: task)
    }

    func hide() {
        dismissTask?.cancel()
        panel.orderOut(nil)
    }

    private func copyImage() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))])
    }

    private func saveImage() {
        let save = NSSavePanel()
        save.allowedContentTypes = [.png]
        save.nameFieldStringValue = "LingType-\(Int(Date().timeIntervalSince1970)).png"
        if save.runModal() == .OK, let url = save.url {
            let rep = NSBitmapImageRep(cgImage: image)
            if let data = rep.representation(using: .png, properties: [:]) {
                try? data.write(to: url)
            }
        }
    }

    private func runOCR() {
        Task {
            let lines = (try? await Capture.recognizeText(in: image)) ?? []
            let text = lines.joined(separator: "\n")
            await MainActor.run {
                if text.isEmpty {
                    self.notify("OCR", "未识别到文字")
                } else {
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setString(text, forType: .string)
                    self.notify("OCR 已复制", String(text.prefix(60)))
                }
                self.hide()
            }
        }
    }

    private func notify(_ title: String, _ body: String) {
        let n = NSUserNotification()
        n.title = title
        n.informativeText = body
        NSUserNotificationCenter.default.deliver(n)
    }
}

struct QuickAccessView: View {
    let image: NSImage
    let onCopy: () -> Void
    let onOCR: () -> Void
    let onSave: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 120)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            HStack(spacing: 12) {
                Button("复制", action: onCopy)
                Button("OCR", action: onOCR)
                Button("保存", action: onSave)
                Spacer()
                Button(action: onClose) { Image(systemName: "xmark") }
                    .buttonStyle(.plain)
            }
            .font(.caption)
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(6)
    }
}