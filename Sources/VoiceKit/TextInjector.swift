import AppKit
import ApplicationServices

/// 听写/粘贴落字：CGEvent Unicode 注入。
/// 关键坑（调研 02 §2.1）：keyboardSetUnicodeString 超过 20 个 UTF-16 code unit 会被
/// 静默截断，必须分块，且不能劈开 surrogate pair（emoji）。
public enum UnicodeChunker {
    /// 按 UTF-16 code unit 上限分块，以字素簇为原子单位，保证不劈开 surrogate pair/emoji。
    /// 单个字素簇本身超过 limit 时独占一块（无法再拆）。纯函数，可单测。
    public static func chunks(for text: String, limit: Int = 20) -> [String] {
        precondition(limit >= 2, "limit 必须 ≥2 才能容纳 surrogate pair")
        var result: [String] = []
        var current = ""
        var currentUnits = 0
        for character in text {
            let width = String(character).utf16.count
            if !current.isEmpty && currentUnits + width > limit {
                result.append(current)
                current = ""
                currentUnits = 0
            }
            current.append(character)
            currentUnits += width
        }
        if !current.isEmpty { result.append(current) }
        return result
    }
}

/// 三级降级落字的第一级：CGEvent 定向注入（需辅助功能权限）。
/// AX 直写与剪贴板 ⌘V 兜底在 M2 补齐（见 ARCHITECTURE §3.3）。
public enum TextInjector {
    public static var hasAccessibilityPermission: Bool {
        AXIsProcessTrusted()
    }

    /// 引导用户授权（弹系统提示）
    @discardableResult
    public static func promptForAccessibility() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    /// 注入文本到指定进程。调用前必须确认 pid 存活（按下热键瞬间抓取的目标）。
    public static func type(text: String, toPid pid: pid_t) {
        guard hasAccessibilityPermission else { return }
        let source = CGEventSource(stateID: .combinedSessionState)
        for chunk in UnicodeChunker.chunks(for: text) {
            var utf16 = Array(chunk.utf16)
            guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
                  let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false)
            else { continue }
            keyDown.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: &utf16)
            keyUp.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: &utf16)
            keyDown.postToPid(pid)
            keyUp.postToPid(pid)
            usleep(10_000) // 块间 10ms（VoiceInk 范式）
        }
    }

    /// 向左扩选 n 个字素（Shift+←），用于选中此前注入的 provisional 文本以便替换。
    public static func selectLeft(graphemes n: Int, toPid pid: pid_t) {
        guard hasAccessibilityPermission, n > 0 else { return }
        let source = CGEventSource(stateID: .combinedSessionState)
        for _ in 0..<n {
            guard let down = CGEvent(keyboardEventSource: source, virtualKey: 123, keyDown: true),
                  let up = CGEvent(keyboardEventSource: source, virtualKey: 123, keyDown: false) else { continue }
            down.flags = .maskShift
            up.flags = .maskShift
            down.postToPid(pid)
            up.postToPid(pid)
            usleep(2_000)
        }
    }

    /// 实时流式落字：选中上一段 provisional 并以新文本替换（识别渐进修正）。
    public static func replaceProvisional(_ new: String, previous: String, toPid pid: pid_t) {
        guard hasAccessibilityPermission else { return }
        if !previous.isEmpty {
            selectLeft(graphemes: previous.count, toPid: pid)
        }
        if !new.isEmpty {
            type(text: new, toPid: pid)
        }
    }
}