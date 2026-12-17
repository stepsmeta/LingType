import SwiftUI
import LingTypeAI
import LingTypeCore
import VoiceKit

/// 菜单栏主面板：模块开关 + 快捷入口 + 剪贴板速览。
struct HostPanelView: View {
    @ObservedObject var coordinator: HostCoordinator
    @AppStorage("module.voice") private var voiceEnabled = true
    @AppStorage("module.capture") private var captureEnabled = true
    @AppStorage("module.clipboard") private var clipboardEnabled = true
    @AppStorage("module.chat") private var chatEnabled = true

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            moduleSection
            quickActions
            if clipboardEnabled { recentSection }
            Divider()
            footer
        }
        .padding(16)
        .frame(width: 330)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "keyboard")
                .font(.title3)
                .foregroundStyle(Color.accentColor)
            Text("LingType")
                .font(.headline)
            Spacer()
            HStack(spacing: 4) {
                Image(systemName: "lock.shield")
                Text("本地")
            }
            .font(.caption)
            .foregroundStyle(.green)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(.quaternary.opacity(0.5), in: Capsule())
        }
    }

    private var moduleSection: some View {
        VStack(spacing: 0) {
            moduleRow("waveform", "语音听写", .voice, isOn: $voiceEnabled)
            insetDivider
            moduleRow("camera.viewfinder", "截图 OCR", .capture, isOn: $captureEnabled)
            insetDivider
            moduleRow("doc.on.clipboard", "剪贴板", .clipboard, isOn: $clipboardEnabled)
                .onChange(of: clipboardEnabled) { on in coordinator.setClipboardEnabled(on) }
            insetDivider
            moduleRow("bubble.left.and.bubble.right", "AI Chat", .chat, isOn: $chatEnabled)
        }
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }

    private func moduleRow(_ symbol: String, _ title: String, _ action: HotkeyAction,
                           isOn: Binding<Bool>) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(width: 18)
            Text(title).font(.callout)
            Spacer()
            Text(coordinator.hotkeys.binding(action).display)
                .font(.caption)
                .foregroundStyle(.secondary)
            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
    }

    private var insetDivider: some View {
        Divider().padding(.leading, 38)
    }

    private var quickActions: some View {
        HStack(spacing: 8) {
            Button { coordinator.chatPanel.show() } label: {
                Label("Chat", systemImage: "bubble.left.and.bubble.right")
                    .frame(maxWidth: .infinity)
            }
            Button { coordinator.clipboardPanel.show() } label: {
                Label("剪贴板", systemImage: "doc.on.clipboard")
                    .frame(maxWidth: .infinity)
            }
            Button { coordinator.capture.captureRegion() } label: {
                Label("截图", systemImage: "camera.viewfinder")
                    .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.bordered)
        .font(.callout)
        .labelStyle(.titleAndIcon)
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("最近复制")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            VStack(spacing: 0) {
                if coordinator.clipboard.entries.isEmpty {
                    Text("暂无历史")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                } else {
                    ForEach(Array(coordinator.clipboard.entries.prefix(4).enumerated()), id: \.element.id) { index, entry in
                        if index > 0 { Divider().padding(.leading, 12) }
                        HStack(spacing: 8) {
                            Text(entry.displayText)
                                .lineLimit(1)
                                .font(.callout)
                            Spacer(minLength: 8)
                            Text(entry.date, style: .relative)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                    }
                }
            }
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private var footer: some View {
        HStack {
            SettingsLink { Text("设置…") }
                .buttonStyle(.borderless)
            Spacer()
            TimelineView(.periodic(from: .now, by: 2)) { _ in
                Button { coordinator.fixAccessibility() } label: {
                    Label(coordinator.hasAccessibility ? "辅助功能已授权" : "辅助功能未授权",
                          systemImage: coordinator.hasAccessibility ? "checkmark.shield" : "exclamationmark.shield")
                        .foregroundStyle(coordinator.hasAccessibility ? Color.green : Color.orange)
                }
                .buttonStyle(.borderless)
                .help("听写的实时落字与光标定位需要辅助功能权限。已授权仍提示？在列表中把 LingType 开关关闭再打开（图标带蓝锁表示需重新确认），或移除后重新添加。")
            }
            Button("退出") { NSApp.terminate(nil) }
                .buttonStyle(.borderless)
        }
        .font(.caption)
    }
}

// MARK: - 设置

struct SettingsView: View {
    @ObservedObject var providers: ProviderStore
    @ObservedObject var voiceModes: VoiceModeStore
    @ObservedObject var hotkeys: HotkeyStore

    var body: some View {
        TabView {
            ProviderSettingsView(providers: providers)
                .tabItem { Label("云端模型", systemImage: "cloud") }
            LocalModelSettingsView()
                .tabItem { Label("本地模型", systemImage: "cpu") }
            VoiceSettingsView(store: voiceModes)
                .tabItem { Label("语音", systemImage: "waveform") }
            HotkeySettingsView(store: hotkeys)
                .tabItem { Label("快捷键", systemImage: "keyboard") }
            AboutView()
                .tabItem { Label("关于", systemImage: "info.circle") }
        }
        .frame(width: 640, height: 520)
    }
}

struct VoiceSettingsView: View {
    @ObservedObject var store: VoiceModeStore

    var body: some View {
        Form {
            Section("听写方式") {
                Text("按住 ⌃⌥D 说话，松开后自动润色并落字到光标处（Push-to-talk）。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("听写模式（可绑定到 App）") {
                ForEach($store.modes) { $mode in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            TextField("名称", text: $mode.name).frame(width: 120)
                            TextField("语气提示（如：正式的书面）", text: $mode.tone)
                            TextField("绑定 App Bundle ID（可选）", text: Binding(
                                get: { $mode.wrappedValue.appBundleID ?? "" },
                                set: { $mode.wrappedValue.appBundleID = $0.isEmpty ? nil : $0 }))
                                .frame(width: 200)
                            Button(role: .destructive) {
                                store.modes.removeAll { $0.id == mode.id }
                                store.save()
                            } label: { Image(systemName: "trash") }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Button("添加模式") {
                    store.modes.append(VoiceMode(id: UUID().uuidString.prefix(8).description,
                                                 name: "新模式", tone: ""))
                    store.save()
                }
                Button("保存") { store.save() }
            }
            Section("个人热词（每行一个，提升专有名词识别）") {
                TextEditor(text: $store.hotwordsText)
                    .frame(height: 100)
                    .font(.callout)
                    .onChange(of: store.hotwordsText) { _ in store.save() }
            }
        }
        .formStyle(.grouped)
    }
}

struct ProviderSettingsView: View {
    @ObservedObject var providers: ProviderStore
    @State private var keyInput = ""
    @State private var newName = ""
    @State private var newURL = ""
    @State private var newModel = ""

    var body: some View {
        Form {
            Section("当前 Provider") {
                Picker("选择", selection: $providers.selectedID) {
                    ForEach(providers.configs) { cfg in Text(cfg.name).tag(cfg.id) }
                }
                .onChange(of: providers.selectedID) { _ in
                    providers.save()
                    keyInput = providers.key(for: providers.selectedID)
                }
                if let cfg = providers.selectedConfig {
                    LabeledContent("Base URL", value: cfg.baseURL).font(.caption)
                    LabeledContent("模型", value: cfg.defaultModel).font(.caption)
                    SecureField("API Key（存 Keychain）", text: $keyInput)
                        .onSubmit { providers.setKey(keyInput, for: providers.selectedID) }
                    HStack {
                        Button("保存 Key") { providers.setKey(keyInput, for: providers.selectedID) }
                        Spacer()
                        Text(providers.key(for: providers.selectedID).isEmpty ? "未配置" : "已配置")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            Section("添加自定义 OpenAI 兼容端点") {
                TextField("名称", text: $newName)
                TextField("Base URL（…/v1）", text: $newURL)
                TextField("模型名", text: $newModel)
                Button("添加") {
                    guard !newName.isEmpty, !newURL.isEmpty else { return }
                    providers.addCustom(name: newName, baseURL: newURL, model: newModel)
                    newName = ""; newURL = ""; newModel = ""
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { keyInput = providers.key(for: providers.selectedID) }
    }
}

struct LocalModelSettingsView: View {
    var body: some View {
        Form {
            Section("本地推理（MLX，全离线）") {
                LabeledContent("候选/纠错/问答", value: "Qwen3.5-0.8B · 4bit")
                LabeledContent("语音识别", value: "系统 SpeechAnalyzer（macOS 26）")
                LabeledContent("权重内存", value: "约 424 MB")
                LabeledContent("稳态首 token", value: "53–103 ms（M1 Pro 实测）")
            }
            Section("说明") {
                Text("本地模型在宿主启动时自动加载并预热。输入法候选始终由本地词库即时产出，AI 重排异步增强，绝不阻塞打字。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct HotkeySettingsView: View {
    @ObservedObject var store: HotkeyStore
    var body: some View {
        Form {
            Section("全局快捷键") {
                ForEach(HotkeyAction.allCases) { action in
                    HotkeyRow(action: action, store: store)
                }
                LabeledContent("输入中按 =", value: "就地问 AI（回车发送）")
                if !store.warning.isEmpty {
                    Text(store.warning).font(.caption).foregroundStyle(.orange)
                }
                Text("全局热键会占用对应组合键。若与其它软件冲突，请改键或关闭该开关。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("面板内") {
                LabeledContent("↵", value: "确认 / 粘贴 / 发送")
                LabeledContent("esc", value: "关闭 / 取消")
            }
        }
        .formStyle(.grouped)
    }
}

struct AboutView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "keyboard.badge.ellipsis").font(.system(size: 48))
            Text("LingType").font(.title.bold())
            Text("中文创作者的本地 AI 输入台").foregroundStyle(.secondary)
            Text("GPL-3.0 开源 · 全离线 · 无账号 · 无遥测").font(.caption)
            Link("github.com/stepsmeta/LingType", destination: URL(string: "https://github.com/stepsmeta/LingType")!)
                .font(.caption)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}