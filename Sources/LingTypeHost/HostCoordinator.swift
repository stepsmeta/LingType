import AppKit
import Combine
import LingTypeCore

/// 宿主总编排：持有各模块面板/控制器，注册全局快捷键，管理模块开关。
final class HostCoordinator: ObservableObject {
    let clipboard = ClipboardStore()
    let providers = ProviderStore()
    let voiceModes = VoiceModeStore()
    let capture = CaptureController()
    let hotkeys = HotkeyStore()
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
        hotkeys.onChange = { [weak self] in self?.registerHotkeys() }
        registerHotkeys()
    }

    func setClipboardEnabled(_ on: Bool) {
        if on { clipboard.start() } else { clipboard.stop() }
    }

    private func registerHotkeys() {
        HotkeyHub.shared.unregisterAll()
        // 默认 ⌃⌥ 家族（避开系统输入源切换与常见 App 快捷键）；用户可在面板改键 / 关闭以消除冲突。
        var failed: [String] = []
        let b = { [hotkeys] (a: HotkeyAction) in hotkeys.binding(a) }
        if b(.chat).enabled {
            if !HotkeyHub.shared.register(b(.chat).combo, handler: { [weak self] in self?.chatPanel.toggle() }) {
                failed.append(HotkeyAction.chat.title)
            }
        }
        if b(.clipboard).enabled {
            if !HotkeyHub.shared.register(b(.clipboard).combo, handler: { [weak self] in self?.clipboardPanel.toggle() }) {
                failed.append(HotkeyAction.clipboard.title)
            }
        }
        if b(.capture).enabled {
            if !HotkeyHub.shared.register(b(.capture).combo, handler: { [weak self] in self?.capture.captureRegion() }) {
                failed.append(HotkeyAction.capture.title)
            }
        }
        if b(.ai).enabled {
            if !HotkeyHub.shared.register(b(.ai).combo, handler: { [weak self] in self?.chatPanel.showWithSelection() }) {
                failed.append(HotkeyAction.ai.title)
            }
        }
        if b(.voice).enabled, #available(macOS 26.0, *) {
            let ok = HotkeyHub.shared.registerHold(
                b(.voice).combo,
                down: { [weak self] in (self?.voiceController as? VoiceController)?.beginPushToTalk() },
                up: { [weak self] in (self?.voiceController as? VoiceController)?.endPushToTalk() })
            if !ok { failed.append(HotkeyAction.voice.title) }
        }
        hotkeys.warning = failed.isEmpty ? ""
            : "以下快捷键被其它程序占用、注册失败：\(failed.joined(separator: "、"))。请改键或关闭。"
    }
}