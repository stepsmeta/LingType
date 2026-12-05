import AppKit
import ApplicationServices

/// 安全粘贴事务：写剪贴板 → 合成 ⌘V → 延时恢复原内容。
/// 无辅助功能权限时退化为仅复制。
public enum Paster {
    public static func paste(text: String) {
        let pb = NSPasteboard.general
        let previous = pb.string(forType: .string)
        pb.clearContents()
        pb.setString(text, forType: .string)

        guard AXIsProcessTrusted() else { return } // 仅复制，用户手动 ⌘V

        let source = CGEventSource(stateID: .combinedSessionState)
        let down = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true) // V
        let up = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            if let previous {
                pb.clearContents()
                pb.setString(previous, forType: .string)
            }
        }
    }
}