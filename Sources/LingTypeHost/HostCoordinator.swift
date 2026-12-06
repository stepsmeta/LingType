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
        // 统一 ⌃⌥ 家族：避开系统 ⌃Space/⌃⌥Space（输入源切换）与常见 App 快捷键（⌘⇧V 粘贴匹配、⌘⇧2 切标签、⌥Space Raycast）。
        // ⌃⌥C → Chat
        HotkeyHub.shared.register(.init(keyCode: HotkeyHub.Key.c, modifiers: HotkeyHub.Mod.control | HotkeyHub.Mod.option)) { [weak self] in
            self?.chatPanel.toggle()
        }
        // ⌃⌥V → 剪贴板
        HotkeyHub.shared.register(.init(keyCode: HotkeyHub.Key.v, modifiers: HotkeyHub.Mod.control | HotkeyHub.Mod.option)) { [weak self] in
            self?.clipboardPanel.toggle()
        }
        // ⌃⌥S → 截图
        HotkeyHub.shared.register(.init(keyCode: HotkeyHub.Key.s, modifiers: HotkeyHub.Mod.control | HotkeyHub.Mod.option)) { [weak self] in
            self?.capture.captureRegion()
        }
        // ⌃⌥D 按住说话（Push-to-talk），松开结束并润色落字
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