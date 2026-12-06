import AppKit
import SwiftUI
import LingTypeAI
import LingTypeCore

/// ⌃⌥C Chat 浮窗：本地/云端 BYOK、SSE 流式、选中文字即问、剪贴板上下文、会话历史、Markdown。
final class ChatPanel {
    private let panel: FloatingPanel
    let model: ChatModel
    private var isVisible = false
    private var escMonitor: Any?

    init(providers: ProviderStore) {
        model = ChatModel(providers: providers)
        panel = FloatingPanel(width: 600, height: 520, allowsKey: true)
        panel.contentView = NSHostingView(rootView: ChatView(model: model, onClose: { [weak self] in
            self?.hide()
        }))
    }

    func toggle() { isVisible ? hide() : show() }

    /// 「AI 处理选中文字」热键入口（对标 Writing Tools / PopClip / Raycast 的选中+唤起模式）。
    func showWithSelection() {
        if let selection = SelectedText.current() {
            model.attachContext(selection, label: "选中文字")
        }
        show()
    }

    func show() {
        isVisible = true
        // 自动附带前台 App 选中的文字（选中即问）
        if let selection = SelectedText.current() {
            model.attachContext(selection, label: "选中文字")
        }
        panel.present()
        // Esc 关闭（不受输入框焦点影响）
        escMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { self?.hide(); return nil }
            return event
        }
    }

    func hide() {
        isVisible = false
        panel.orderOut(nil)
        if let monitor = escMonitor {
            NSEvent.removeMonitor(monitor)
            escMonitor = nil
        }
    }
}

// MARK: - 历史

struct ChatRecord: Codable, Identifiable {
    var id: UUID
    var title: String
    var messages: [ChatMessage]
    var date: Date
}

private struct ChatPersist: Codable {
    var current: [ChatMessage]
    var history: [ChatRecord]
}

// MARK: - Model

final class ChatModel: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var input = ""
    @Published var isStreaming = false
    @Published var streamingText = ""
    @Published var errorText: String?
    @Published var pendingContext: String?
    @Published var contextLabel = ""
    @Published var history: [ChatRecord] = []
    let providers: ProviderStore

    private let storeURL: URL

    init(providers: ProviderStore) {
        self.providers = providers
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = support.appendingPathComponent("LingType", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        storeURL = dir.appendingPathComponent("chat.json")
        load()
    }

    var isLocal: Bool { providers.selectedID == "local" }

    func attachContext(_ text: String, label: String) {
        pendingContext = text
        contextLabel = label
    }

    func removeContext() {
        pendingContext = nil
        contextLabel = ""
    }

    func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isStreaming else { return }
        input = ""
        errorText = nil
        messages.append(ChatMessage(role: .user, content: text))

        var modelMessages = messages
        if let context = pendingContext {
            modelMessages.insert(ChatMessage(role: .system, content: "以下是用户提供的参考上下文：\n\(context)"),
                                at: 0)
        }
        removeContext()

        isStreaming = true
        streamingText = ""
        Task { [weak self] in
            guard let self else { return }
            var acc = ""
            do {
                if self.isLocal {
                    let stream = await LocalMLXEngine.shared.streamChat(messages: modelMessages)
                    for try await chunk in stream {
                        acc += chunk
                        let snapshot = acc
                        await MainActor.run { self.streamingText = snapshot }
                    }
                } else {
                    guard let provider = self.providers.activeProvider() else {
                        await MainActor.run {
                            self.errorText = "请先在设置中填入 API Key"
                            self.isStreaming = false
                        }
                        return
                    }
                    for try await chunk in provider.stream(messages: modelMessages, options: GenerationOptions()) {
                        acc += chunk
                        let snapshot = acc
                        await MainActor.run { self.streamingText = snapshot }
                    }
                }
                await MainActor.run {
                    self.messages.append(ChatMessage(role: .assistant, content: acc))
                    self.streamingText = ""
                    self.isStreaming = false
                    self.save()
                }
            } catch {
                await MainActor.run {
                    self.errorText = error.localizedDescription
                    self.streamingText = ""
                    self.isStreaming = false
                }
            }
        }
    }

    func newSession() {
        archiveCurrent()
        messages.removeAll()
        errorText = nil
        save()
    }

    func restore(_ record: ChatRecord) {
        archiveCurrent()
        messages = record.messages
        history.removeAll { $0.id == record.id }
        save()
    }

    private func archiveCurrent() {
        guard !messages.isEmpty else { return }
        let title = String(messages.first(where: { $0.role == .user })?.content.prefix(24) ?? "会话")
        history.insert(ChatRecord(id: UUID(), title: title, messages: messages, date: Date()), at: 0)
        if history.count > 30 { history.removeLast(history.count - 30) }
    }

    private func load() {
        guard let data = try? Data(contentsOf: storeURL),
              let persist = try? JSONDecoder().decode(ChatPersist.self, from: data) else { return }
        messages = persist.current
        history = persist.history
    }

    private func save() {
        let persist = ChatPersist(current: messages, history: history)
        guard let data = try? JSONEncoder().encode(persist) else { return }
        try? data.write(to: storeURL)
    }
}

// MARK: - View

struct ChatView: View {
    @ObservedObject var model: ChatModel
    let onClose: () -> Void
    @State private var showHistory = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            messagesView
            Divider()
            contextBar
            quickActions
            inputBar
        }
        .background(.regularMaterial)
        .onExitCommand { onClose() }
        .overlay(
            Button("") { onClose() }
                .keyboardShortcut(.cancelAction)
                .opacity(0).frame(width: 0, height: 0)
        )
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .foregroundStyle(.tint)
            Text("LingType Chat").font(.headline)
            Spacer()
            Picker("", selection: Binding(
                get: { model.providers.selectedID },
                set: { model.providers.selectedID = $0; model.providers.save() })) {
                ForEach(model.providers.configs) { cfg in
                    Text(cfg.name).tag(cfg.id)
                }
            }
            .labelsHidden()
            .frame(width: 160)
            Menu {
                Button("新会话") { model.newSession() }
                Divider()
                ForEach(model.history) { record in
                    Button("\(record.title)  ·  \(record.date.formatted(date: .abbreviated, time: .shortened))") {
                        model.restore(record)
                    }
                }
            } label: {
                Image(systemName: "clock.arrow.circlepath")
            }
            .menuStyle(.borderlessButton)
            .frame(width: 28)
            .help("会话历史")
            Button { onClose() } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("关闭（esc）")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var messagesView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if model.messages.isEmpty && model.streamingText.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "sparkles")
                                .font(.title2).foregroundStyle(.tertiary)
                            Text(model.isLocal ? "本地 Qwen3.5 就绪（完全离线）" : "云端模型就绪")
                                .font(.callout).foregroundStyle(.secondary)
                            Text("选中任意文字后按 ⌃⌥A 就地处理，或 ⌃⌥C 打开对话")
                                .font(.caption).foregroundStyle(.tertiary)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 48)
                    }
                    ForEach(Array(model.messages.enumerated()), id: \.offset) { _, msg in
                        bubble(msg)
                    }
                    if !model.streamingText.isEmpty {
                        bubble(ChatMessage(role: .assistant, content: model.streamingText))
                    }
                    if let err = model.errorText {
                        Text(err).font(.caption).foregroundStyle(.red)
                    }
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .onChange(of: model.messages.count) { _ in
                withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
            }
            .onChange(of: model.streamingText) { _ in
                proxy.scrollTo("bottom", anchor: .bottom)
            }
        }
    }

    private func bubble(_ msg: ChatMessage) -> some View {
        HStack {
            if msg.role == .user { Spacer(minLength: 48) }
            Group {
                if msg.role == .assistant {
                    MarkdownText(text: msg.content)
                } else {
                    Text(msg.content)
                }
            }
            .font(.callout)
            .textSelection(.enabled)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(msg.role == .user ? AnyShapeStyle(Color.accentColor.opacity(0.18))
                                          : AnyShapeStyle(.quaternary.opacity(0.5)),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            if msg.role != .user { Spacer(minLength: 48) }
        }
    }

    @ViewBuilder
    private var contextBar: some View {
        if let context = model.pendingContext {
            HStack(spacing: 6) {
                Image(systemName: "paperclip").font(.caption)
                Text("\(model.contextLabel)：\(context.prefix(40))…")
                    .font(.caption).lineLimit(1)
                Spacer()
                Button { model.removeContext() } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).font(.caption)
                    .help("移除上下文")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
            .padding(.horizontal, 12)
            .padding(.top, 8)
        }
    }

    /// 选中文字后的快捷动作（对标 Writing Tools / PopClip 的就地处理）。
    @ViewBuilder
    private var quickActions: some View {
        if model.pendingContext != nil {
            HStack(spacing: 6) {
                ForEach(Self.actions, id: \.0) { name, prompt in
                    Button(name) {
                        model.input = prompt
                        model.send()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(model.isStreaming)
                }
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
        }
    }

    private static let actions: [(String, String)] = [
        ("润色", "润色以下文字：删除口语词、补全标点、中文与英文/数字之间加空格，保持原意，只输出结果。"),
        ("改写", "用更清晰流畅的书面语改写以下文字，保持原意，只输出结果。"),
        ("翻译", "把以下文字翻译为英文（若原文为英文则译为中文），只输出译文。"),
        ("解释", "简要解释以下文字的含义。"),
        ("总结", "用一句话总结以下文字。"),
    ]

    private var inputBar: some View {
        HStack(spacing: 8) {
            Button {
                if let s = SelectedText.current() { model.attachContext(s, label: "选中文字") }
            } label: { Image(systemName: "text.cursor") }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("引用选中文字")
            Button {
                if let s = NSPasteboard.general.string(forType: .string), !s.isEmpty {
                    model.attachContext(s, label: "剪贴板")
                }
            } label: { Image(systemName: "doc.on.clipboard") }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("引用剪贴板")
            TextField("问点什么…（↵ 发送）", text: $model.input, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.callout)
                .lineLimit(1...4)
                .onSubmit { model.send() }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
            Button { model.send() } label: {
                Image(systemName: model.isStreaming ? "ellipsis.circle" : "arrow.up.circle.fill")
                    .font(.title2)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tint)
            .disabled(model.isStreaming)
            .help("发送")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.bar)
    }
}

/// Markdown 渲染（行内语法 + 保留换行；解析失败回退纯文本）。
struct MarkdownText: View {
    let text: String
    var body: some View {
        if let attributed = try? AttributedString(
            markdown: text,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
            Text(attributed)
        } else {
            Text(text)
        }
    }
}