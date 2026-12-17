import AppKit
import ApplicationServices

/// 定位前台 App 的光标 / 输入框屏幕矩形，用于把录制指示器锚定在光标处。
public enum CaretLocator {
    /// 优先光标/选区 bounds；退化为聚焦输入框的 bounds；再退化 nil（调用方用底部兜底）。
    public static func rect() -> CGRect? {
        guard AXIsProcessTrusted() else { return nil }
        let system = AXUIElementCreateSystemWide()
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let element = focused, CFGetTypeID(element) == AXUIElementGetTypeID() else { return nil }
        let ax = unsafeBitCast(element, to: AXUIElement.self)

        var bounds: CFTypeRef?
        if AXUIElementCopyAttributeValue(ax, "AXSelectedTextBounds" as CFString, &bounds) == .success,
           let value = bounds, CFGetTypeID(value) == AXValueGetTypeID() {
            var r = CGRect.zero
            if AXValueGetValue(unsafeBitCast(value, to: AXValue.self), .cgRect, &r), r.width > 0 || r.height > 0 {
                return r
            }
        }
        var pos: CFTypeRef?
        var size: CFTypeRef?
        if AXUIElementCopyAttributeValue(ax, kAXPositionAttribute as CFString, &pos) == .success,
           AXUIElementCopyAttributeValue(ax, kAXSizeAttribute as CFString, &size) == .success,
           let p = pos, let s = size,
           CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() {
            var point = CGPoint.zero
            var sz = CGSize.zero
            if AXValueGetValue(unsafeBitCast(p, to: AXValue.self), .cgPoint, &point),
               AXValueGetValue(unsafeBitCast(s, to: AXValue.self), .cgSize, &sz), sz.width > 0 {
                return CGRect(origin: point, size: sz)
            }
        }
        return nil
    }
}