import AppKit
import LingTypeCore

/// changeCount 轮询监听（无官方通知 API，Maccy 范式）。
/// 捕获全类型：文本/富文本/图片/文件；隐私类型（密码管理器等）一律跳过。
public final class ClipboardMonitor {
    public var onCapture: ((ClipboardCapture) -> Void)?

    private let pasteboard = NSPasteboard.general
    private var lastChangeCount: Int
    private var timer: Timer?
    private let ownBundleID = Bundle.main.bundleIdentifier ?? "com.lingtype.host"

    public init() {
        lastChangeCount = pasteboard.changeCount
    }

    public func start(interval: TimeInterval = 0.5) {
        stop()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.poll()
        }
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func poll() {
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount

        let types = pasteboard.types ?? []
        guard !PrivacyPasteboardType.shouldSkip(types: types) else { return }
        if let source = pasteboard.string(forType: PrivacyPasteboardType.source),
           source == ownBundleID { return }

        let sourceApp = NSWorkspace.shared.frontmostApplication?.bundleIdentifier

        // 文件（优先，含多文件）
        if types.contains(.fileURL),
           let urls = pasteboard.readObjects(forClasses: [NSURL.self],
                                             options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !urls.isEmpty {
            onCapture?(ClipboardCapture(kind: .file, filePaths: urls.map(\.path), sourceApp: sourceApp))
            return
        }

        // 图片
        if types.contains(.png) || types.contains(.tiff) {
            if let image = NSImage(pasteboard: pasteboard),
               let tiff = image.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                onCapture?(ClipboardCapture(kind: .image, imageData: png, sourceApp: sourceApp))
                return
            }
        }

        // 文本 / 富文本
        if let text = pasteboard.string(forType: .string),
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let isRich = types.contains(.rtf) || types.contains(.html) || types.contains(.rtfd)
            onCapture?(ClipboardCapture(kind: isRich ? .rich : .text,
                                        text: text, sourceApp: sourceApp))
        }
    }
}