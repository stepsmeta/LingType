import AppKit
import ApplicationServices

/// 剪贴板粘贴：写入内容 → 合成 ⌘V。无辅助功能权限时仅复制。
public enum Paster {
    public static func paste(text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        synthesizeCmdV()
    }

    public static func paste(imageData: Data) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setData(imageData, forType: .png)
        synthesizeCmdV()
    }

    public static func pasteFiles(_ paths: [String]) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects(paths.map { URL(fileURLWithPath: $0) as NSURL })
        synthesizeCmdV()
    }

    private static func synthesizeCmdV() {
        guard AXIsProcessTrusted() else { return } // 仅复制，用户手动 ⌘V
        let source = CGEventSource(stateID: .combinedSessionState)
        let down = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true) // V
        let up = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }
}