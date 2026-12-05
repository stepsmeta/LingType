import AppKit
import Combine
import LingTypeCore

/// 宿主总编排：持有各模块面板/控制器，注册全局快捷键，管理模块开关。
final class HostCoordinator: ObservableObject {
    let clipboard = ClipboardStore()
    let providers = ProviderStore()
    let voiceModes = VoiceModeStore()
    let capture = CaptureController()
    lazy var clipboardPanel = ClipboardPanel(store: clipboard)
    lazy var chatPanel = ChatPanel(providers: providers)
    private var voiceController: AnyObject?

    func start() {
        if UserDefaults.standard.object(forKey: "module.clipboard") == nil {
            UserDefaults.standard.set(true, forKey: "module.clipboard")
        }
        if UserDefaults.standard.bool(forKey: "module.clipboard") { clipboard.start() }
        if #available(macOS 26.0, *) {
            voiceController = VoiceController(modeStore: voiceModes)
        }
        registerHotkeys()
    }

    func setClipboardEnabled(_ on: Bool) {
        if on { clipboard.start() } else { clipboard.stop() }
    }

    private func registerHotkeys() {
        HotkeyHub.shared.unregisterAll()
        // ⌥Space → Chat
        HotkeyHub.shared.register(.init(keyCode: HotkeyHub.Key.space, modifiers: HotkeyHub.Mod.option)) { [weak self] in
            self?.chatPanel.toggle()
        }
        // ⌘⇧V → 剪贴板
        HotkeyHub.shared.register(.init(keyCode: HotkeyHub.Key.v, modifiers: HotkeyHub.Mod.cmd | HotkeyHub.Mod.shift)) { [weak self] in
            self?.clipboardPanel.toggle()
        }
        // ⌘⇧2 → 截图
        HotkeyHub.shared.register(.init(keyCode: HotkeyHub.Key.two, modifiers: HotkeyHub.Mod.cmd | HotkeyHub.Mod.shift)) { [weak self] in
            self?.capture.captureRegion()
        }
        // ⌃⌥D 按住说话（Push-to-talk），松开结束并润色落字（避开系统 ⌃⌥Space 冲突）
        if #available(macOS 26.0, *) {
            HotkeyHub.shared.registerHold(
                .init(keyCode: HotkeyHub.Key.d, modifiers: HotkeyHub.Mod.control | HotkeyHub.Mod.option),
                down: { [weak self] in
                    (self?.voiceController as? VoiceController)?.beginPushToTalk()
                },
                up: { [weak self] in
                    (self?.voiceController as? VoiceController)?.endPushToTalk()
                })
        }
    }
}