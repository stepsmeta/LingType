import SwiftUI
import LingTypeAI
import LingTypeCore

/// 菜单栏主面板：模块开关 + 快捷入口 + 剪贴板速览。
struct HostPanelView: View {
    @ObservedObject var coordinator: HostCoordinator
    @AppStorage("module.voice") private var voiceEnabled = true
    @AppStorage("module.capture") private var captureEnabled = true
    @AppStorage("module.clipboard") private var clipboardEnabled = true
    @AppStorage("module.chat") private var chatEnabled = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("LingType").font(.headline)
                Spacer()
                Label("本地模式", systemImage: "lock.shield")
                    .font(.caption).foregroundStyle(.green)
            }

            GroupBox("模块") {
                Toggle("语音听写（⌃⌥Space）", isOn: $voiceEnabled)
                Toggle("截图 OCR（⌘⇧2）", isOn: $captureEnabled)
                Toggle("剪贴板（⌘⇧V）", isOn: $clipboardEnabled)
                    .onChange(of: clipboardEnabled) { on in coordinator.setClipboardEnabled(on) }
                Toggle("AI Chat（⌥Space）", isOn: $chatEnabled)
            }
            .toggleStyle(.switch)

            HStack(spacing: 8) {
                Button("Chat") { coordinator.chatPanel.show() }
                Button("剪贴板") { coordinator.clipboardPanel.show() }
                Button("截图") { coordinator.capture.captureRegion() }
            }
            .font(.caption)

            if clipboardEnabled {
                GroupBox("最近复制") {
                    if coordinator.clipboard.entries.isEmpty {
                        Text("暂无历史").foregroundStyle(.secondary).font(.caption)
                    } else {
                        ForEach(coordinator.clipboard.entries.prefix(4)) { entry in
                            Text(entry.text).lineLimit(1).font(.callout)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }

            HStack {
                SettingsLink { Text("设置…") }
                Spacer()
                Button("退出") { NSApp.terminate(nil) }
            }
            .font(.caption)
        }
        .padding(14)
        .frame(width: 330)
    }
}

// MARK: - 设置

struct SettingsView: View {
    @ObservedObject var providers: ProviderStore

    var body: some View {
        TabView {
            ProviderSettingsView(providers: providers)
                .tabItem { Label("云端模型", systemImage: "cloud") }
            LocalModelSettingsView()
                .tabItem { Label("本地模型", systemImage: "cpu") }
            HotkeySettingsView()
                .tabItem { Label("快捷键", systemImage: "keyboard") }
            AboutView()
                .tabItem { Label("关于", systemImage: "info.circle") }
        }
        .frame(width: 600, height: 460)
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
    var body: some View {
        Form {
            Section("全局快捷键") {
                LabeledContent("⌥ Space", value: "AI Chat 浮窗")
                LabeledContent("⌃⌥ Space", value: "语音听写（再按一次结束）")
                LabeledContent("⌘⇧ V", value: "剪贴板历史")
                LabeledContent("⌘⇧ 2", value: "区域截图 + OCR")
                LabeledContent("输入中按 =", value: "就地问 AI（回车发送）")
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