import AppKit
import ApplicationServices

/// 读取前台 App 中选中的文字（Accessibility API）。
/// 需要辅助功能权限；无法读取时返回 nil（Electron/终端等可能不支持）。
enum SelectedText {
    static func current() -> String? {
        guard AXIsProcessTrusted() else { return nil }
        let system = AXUIElementCreateSystemWide()
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let element = focused, CFGetTypeID(element) == AXUIElementGetTypeID() else { return nil }
        var selected: CFTypeRef?
        let ax = unsafeBitCast(element, to: AXUIElement.self)
        guard AXUIElementCopyAttributeValue(ax, kAXSelectedTextAttribute as CFString, &selected) == .success,
              let text = selected as? String else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}