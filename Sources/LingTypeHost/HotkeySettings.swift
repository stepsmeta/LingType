import AppKit
import Carbon
import SwiftUI
import LingTypeCore

/// 可自定义的全局快捷键：每个动作可改键、可单独关闭，持久化到 UserDefaults。
/// 全局热键会抢占其它 App 的同组合按键，因此必须允许用户改开 / 关闭以消除冲突。
enum HotkeyAction: String, CaseIterable, Identifiable {
    case capture, clipboard, chat, voice, ai
    var id: String { rawValue }
    var title: String {
        switch self {
        case .capture: return "截图 + 标注"
        case .clipboard: return "剪贴板历史"
        case .chat: return "AI Chat"
        case .voice: return "语音听写（按住）"
        case .ai: return "AI 处理选中文字"
        }
    }
    var defaultBinding: HotkeyBinding {
        let co = UInt32(controlKey | optionKey)
        switch self {
        case .capture: return .init(keyCode: HotkeyHub.Key.s, modifiers: co, enabled: true)
        case .clipboard: return .init(keyCode: HotkeyHub.Key.v, modifiers: co, enabled: true)
        case .chat: return .init(keyCode: HotkeyHub.Key.c, modifiers: co, enabled: true)
        case .voice: return .init(keyCode: HotkeyHub.Key.d, modifiers: co, enabled: true)
        case .ai: return .init(keyCode: 0, modifiers: co, enabled: true)   // ⌃⌥A
        }
    }
}

struct HotkeyBinding: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32
    var enabled: Bool

    var combo: HotkeyHub.Combo { .init(keyCode: keyCode, modifiers: modifiers) }

    /// 系统 / 启动器保留组合，禁止占用（否则会破坏系统功能）。
    var isReserved: Bool {
        let space: UInt32 = 49
        let cmd = UInt32(cmdKey), shift = UInt32(shiftKey), opt = UInt32(optionKey), ctrl = UInt32(controlKey)
        if keyCode == space && (modifiers == ctrl || modifiers == ctrl | opt
            || modifiers == cmd || modifiers == ctrl | cmd) { return true }
        if modifiers == cmd | shift && [18, 19, 20, 21, 23].contains(keyCode) { return true } // ⌘⇧3/4/5/6
        return false
    }

    var display: String {
        var s = ""
        if modifiers & UInt32(controlKey) != 0 { s += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { s += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { s += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { s += "⌘" }
        s += Self.keyName(keyCode)
        return s
    }

    static func keyName(_ code: UInt32) -> String {
        let map: [UInt32: String] = [
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
            11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 31: "O", 32: "U",
            34: "I", 35: "P", 37: "L", 38: "J", 40: "K", 45: "N", 46: "M",
            18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9", 29: "0",
            49: "Space", 36: "↩", 48: "⇥", 51: "⌫", 53: "Esc",
            123: "←", 124: "→", 125: "↓", 126: "↑",
        ]
        return map[code] ?? "Key\(code)"
    }
}

final class HotkeyStore: ObservableObject {
    @Published var bindings: [HotkeyAction: HotkeyBinding] = [:]
    @Published var warning: String = ""
    private let key = "hotkeys.v1"
    var onChange: (() -> Void)?

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([String: HotkeyBinding].self, from: data) {
            for action in HotkeyAction.allCases {
                bindings[action] = saved[action.rawValue] ?? action.defaultBinding
            }
        } else {
            for action in HotkeyAction.allCases { bindings[action] = action.defaultBinding }
        }
    }

    func binding(_ action: HotkeyAction) -> HotkeyBinding {
        bindings[action] ?? action.defaultBinding
    }

    func update(_ action: HotkeyAction, _ binding: HotkeyBinding) {
        bindings[action] = binding
        save()
        onChange?()
    }

    private func save() {
        let raw = Dictionary(uniqueKeysWithValues: bindings.map { ($0.key.rawValue, $0.value) })
        if let data = try? JSONEncoder().encode(raw) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

/// 单行快捷键设置：当前组合 + 改键录制 + 启用开关。
struct HotkeyRow: View {
    let action: HotkeyAction
    @ObservedObject var store: HotkeyStore
    @State private var recording = false
    @State private var monitor: Any?
    @State private var hint = ""

    var body: some View {
        HStack {
            Toggle("", isOn: Binding(
                get: { store.binding(action).enabled },
                set: { var b = store.binding(action); b.enabled = $0; store.update(action, b) }))
                .labelsHidden()
            Text(action.title).frame(width: 110, alignment: .leading)
            Spacer()
            if recording {
                Text("按下新组合… Esc 取消").font(.caption).foregroundStyle(.orange)
            } else {
                Text(store.binding(action).display)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(store.binding(action).enabled ? .primary : .secondary)
            }
            Button(recording ? "取消" : "改键") { recording ? stopRecording() : startRecording() }
                .disabled(!store.binding(action).enabled && !recording)
        }
        .help(hint)
        .onDisappear { stopRecording() }
    }

    private func startRecording() {
        recording = true
        hint = ""
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
            if event.keyCode == 53 { stopRecording(); return nil }
            let mods = carbonModifiers(event.modifierFlags)
            // 必须带修饰键，避免抢占裸键
            guard mods != 0 else { hint = "需至少一个修饰键（⌃⌥⇧⌘）"; return nil }
            var b = store.binding(action)
            b.keyCode = UInt32(event.keyCode)
            b.modifiers = mods
            if b.isReserved { hint = "该组合被系统保留，请换一个"; return nil }
            store.update(action, b)
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        recording = false
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
    }

    private func carbonModifiers(_ flags: NSEvent.ModifierFlags) -> UInt32 {
        var m: UInt32 = 0
        if flags.contains(.control) { m |= UInt32(controlKey) }
        if flags.contains(.option) { m |= UInt32(optionKey) }
        if flags.contains(.shift) { m |= UInt32(shiftKey) }
        if flags.contains(.command) { m |= UInt32(cmdKey) }
        return m
    }
}