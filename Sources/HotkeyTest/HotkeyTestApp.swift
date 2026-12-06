import SwiftUI
import AppKit
import LingTypeCore

// 复现真实 Host 的 SwiftUI App 生命周期 + MenuBarExtra，验证热键派发。
final class TestDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let combos: [(String, HotkeyHub.Combo)] = [
            ("ctrl-opt-c", .init(keyCode: HotkeyHub.Key.c, modifiers: HotkeyHub.Mod.control | HotkeyHub.Mod.option)),
            ("ctrl-opt-s", .init(keyCode: HotkeyHub.Key.s, modifiers: HotkeyHub.Mod.control | HotkeyHub.Mod.option)),
        ]
        for (name, combo) in combos {
            HotkeyHub.shared.register(combo) {
                NSLog("SWIFTUI_HOTKEY_FIRED \(name)")
                FileHandle.standardOutput.write(Data("FIRED \(name)\n".utf8))
            }
        }
        HotkeyHub.shared.registerHold(.init(keyCode: HotkeyHub.Key.d,
                                            modifiers: HotkeyHub.Mod.control | HotkeyHub.Mod.option),
                                      down: { FileHandle.standardOutput.write(Data("FIRED hold-down\n".utf8)) },
                                      up: { FileHandle.standardOutput.write(Data("FIRED hold-up\n".utf8)) })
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