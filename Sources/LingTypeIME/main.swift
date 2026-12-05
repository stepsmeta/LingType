import AppKit
import Carbon
import InputMethodKit
import LingTypeCore

// CLI 维护命令必须在创建 NSApplication 之前处理并 exit（Fire 翻车实录，调研 02 §1.3）。
// 用户在自己图形会话里运行 install.sh 时，Terminal 已在 Aqua 会话，无需 launchctl asuser；
// 仅 root 安装器（PKG postinstall）才需要 launchctl asuser 把调用送进图形会话。
let bundleID = Bundle.main.bundleIdentifier ?? "com.lingtype.inputmethod.LingType"

func lingTypeInputSources(includeAllInstalled: Bool = false) -> [TISInputSource] {
    let filter = [kTISPropertyBundleID as String: bundleID] as CFDictionary
    guard let unmanaged = TISCreateInputSourceList(filter, includeAllInstalled) else { return [] }
    return (unmanaged.takeRetainedValue() as? [TISInputSource]) ?? []
}

func sourceProperty(_ source: TISInputSource, _ key: CFString) -> String? {
    guard let ptr = TISGetInputSourceProperty(source, key) else { return nil }
    return Unmanaged<CFString>.fromOpaque(ptr).takeUnretainedValue() as String
}

func sourceBool(_ source: TISInputSource, _ key: CFString) -> Bool {
    guard let ptr = TISGetInputSourceProperty(source, key) else { return false }
    let cf = Unmanaged<CFBoolean>.fromOpaque(ptr).takeUnretainedValue()
    return CFBooleanGetValue(cf)
}

let args = CommandLine.arguments
if args.contains("--register-input-source") {
    let status = TISRegisterInputSource(Bundle.main.bundleURL as CFURL)
    FileHandle.standardError.write(Data("register: \(status == noErr ? "ok" : "err \(status)")\n".utf8))
    exit(status == noErr ? 0 : 1)
}
if args.contains("--enable-input-source") {
    var ok = true
    for source in lingTypeInputSources() {
        let status = TISEnableInputSource(source)
        if status != noErr { ok = false }
    }
    FileHandle.standardError.write(Data("enable: \(ok ? "ok" : "failed")\n".utf8))
    exit(ok ? 0 : 1)
}
if args.contains("--select-input-source") {
    // 只选择主模式（.Hans）
    if let source = lingTypeInputSources().first(where: {
        sourceProperty($0, kTISPropertyInputSourceID)?.hasSuffix(".Hans") == true
    }) {
        let status = TISSelectInputSource(source)
        exit(status == noErr ? 0 : 1)
    }
    exit(1)
}
if args.contains("--list-input-sources") {
    let visible = lingTypeInputSources()
    let all = lingTypeInputSources(includeAllInstalled: true)
    if all.isEmpty {
        print("（未注册：系统输入源列表里没有 LingType）")
        exit(1)
    }
    for source in all {
        let id = sourceProperty(source, kTISPropertyInputSourceID) ?? "?"
        let enabled = sourceBool(source, kTISPropertyInputSourceIsEnabled)
        let selected = sourceBool(source, kTISPropertyInputSourceIsSelected)
        print("\(id)  enabled=\(enabled) selected=\(selected)")
    }
    if visible.isEmpty {
        print("注：已注册但当前会话尚未刷新 → 需注销重登后才出现在系统设置输入法列表")
    }
    exit(0)
}
if args.contains("--quit") {
    exit(0)
}

guard let server = IMKServer(name: LingTypeXPC.imeConnectionName, bundleIdentifier: bundleID) else {
    NSLog("LingTypeIME: IMKServer 创建失败（检查 InputMethodConnectionName / mach-register entitlement）")
    exit(1)
}

let app = NSApplication.shared
let delegate = AppDelegate(server: server)
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()