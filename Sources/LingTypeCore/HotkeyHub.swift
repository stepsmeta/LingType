import AppKit
import Carbon

/// 全局快捷键中枢：Carbon RegisterEventHotKey（无需任何 TCC 权限）。
/// 支持「按下即触发」与「按住/松开」两种模式（后者用于 Push-to-talk）。
public final class HotkeyHub {
    public static let shared = HotkeyHub()

    public struct Combo {
        public let keyCode: UInt32
        public let modifiers: UInt32
        public init(keyCode: UInt32, modifiers: UInt32) {
            self.keyCode = keyCode
            self.modifiers = modifiers
        }
    }

    public enum Key {
        public static let space: UInt32 = 49
        public static let v: UInt32 = 9
        public static let two: UInt32 = 19
        public static let d: UInt32 = 2
    }
    public enum Mod {
        public static let cmd = UInt32(cmdKey)
        public static let shift = UInt32(shiftKey)
        public static let option = UInt32(optionKey)
        public static let control = UInt32(controlKey)
    }

    private struct Handlers {
        var down: () -> Void
        var up: (() -> Void)?
    }

    private var handlers: [UInt32: Handlers] = [:]
    private var refs: [EventHotKeyRef] = []
    private var nextID: UInt32 = 1
    private var installed = false

    private init() {}

    /// 按下即触发。
    public func register(_ combo: Combo, handler: @escaping () -> Void) {
        register(combo, down: handler, up: nil)
    }

    /// 按住触发 down，松开触发 up（Push-to-talk）。
    public func registerHold(_ combo: Combo, down: @escaping () -> Void, up: @escaping () -> Void) {
        register(combo, down: down, up: up)
    }

    private func register(_ combo: Combo, down: @escaping () -> Void, up: (() -> Void)?) {
        installHandlerIfNeeded()
        let id = nextID
        nextID += 1
        handlers[id] = Handlers(down: down, up: up)
        var ref: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: OSType(0x4C545950), id: id) // 'LTYP'
        let status = RegisterEventHotKey(combo.keyCode, combo.modifiers, hotKeyID,
                                         GetApplicationEventTarget(), 0, &ref)
        if status == noErr, let ref { refs.append(ref) }
        else { NSLog("LingType hotkey register failed: \(status)") }
    }

    public func unregisterAll() {
        for ref in refs { UnregisterEventHotKey(ref) }
        refs.removeAll()
        handlers.removeAll()
    }

    private func installHandlerIfNeeded() {
        guard !installed else { return }
        installed = true
        var spec = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                          eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                          eventKind: UInt32(kEventHotKeyReleased)),
        ]
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ -> OSStatus in
            var hkID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject),
                              EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &hkID)
            let isPress = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            DispatchQueue.main.async {
                let h = HotkeyHub.shared.handlers[hkID.id]
                if isPress { h?.down() } else { h?.up?() }
            }
            return noErr
        }, spec.count, &spec, nil, nil)
    }
}