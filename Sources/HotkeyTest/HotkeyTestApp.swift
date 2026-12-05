import SwiftUI
import AppKit
import LingTypeCore

// 复现真实 Host 的 SwiftUI App 生命周期 + MenuBarExtra，验证热键派发。
final class TestDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let combos: [(String, HotkeyHub.Combo)] = [
            ("opt-space", .init(keyCode: HotkeyHub.Key.space, modifiers: HotkeyHub.Mod.option)),
            ("cmd-shift-2", .init(keyCode: HotkeyHub.Key.two, modifiers: HotkeyHub.Mod.cmd | HotkeyHub.Mod.shift)),
        ]
        for (name, combo) in combos {
            HotkeyHub.shared.register(combo) {
                NSLog("SWIFTUI_HOTKEY_FIRED \(name)")
                FileHandle.standardOutput.write(Data("FIRED \(name)\n".utf8))
            }
        }
        FileHandle.standardOutput.write(Data("READY-SWIFTUI\n".utf8))
    }
}

@main
struct HotkeyTestApp: App {
    @NSApplicationDelegateAdaptor(TestDelegate.self) var delegate
    var body: some Scene {
        MenuBarExtra("HKTest", systemImage: "keyboard") {
            Text("test")
        }
    }
}