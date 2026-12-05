import AppKit
import SwiftUI
import LingTypeAI
import LingTypeCore

/// ⌥Space Chat 浮窗：BYOK 多厂商、SSE 流式、就地问答。
final class ChatPanel {
    private let panel: FloatingPanel
    let model: ChatModel
    private var isVisible = false

    init(providers: ProviderStore) {
        model = ChatModel(providers: providers)
        panel = FloatingPanel(width: 560, height: 480, allowsKey: true)
        panel.contentView = NSHostingView(rootView: ChatView(model: model))
    }

    func toggle() {
        if isVisible { hide() } else { show() }
    }
    func show() {
        isVisible = true
        panel.present()
    }
    func hide() {
        isVisible = false
        panel.orderOut(nil)
    }
}

final class ChatModel: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var input = ""
    @Published var isStreaming = false
    @Published var streamingText = ""
    @Published var errorText: String?
    let providers: ProviderStore

    init(providers: ProviderStore) {
        self.providers = providers
    }

    func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isStreaming else { return }
        input = ""
        errorText = nil
        messages.append(ChatMessage(role: .user, content: text))
        guard let provider = providers.activeProvider() else {
            errorText = "请先在设置中配置云端模型并填入 API Key"
            return
        }
        isStreaming = true
        streamingText = ""
        let history = messages
        Task { [weak self] in
            var acc = ""
            do {
                for try await chunk in provider.stream(messages: history, options: GenerationOptions()) {
                    acc += chunk
                    let snapshot = acc
                    await MainActor.run { self?.streamingText = snapshot }
                }
                await MainActor.run {
                    self?.messages.append(ChatMessage(role: .assistant, content: acc))
                    self?.streamingText = ""
                    self?.isStreaming = false
                }
            } catch {
                await MainActor.run {
                    self?.errorText = error.localizedDescription
                    self?.streamingText = ""
                    self?.isStreaming = false
                }
            }
        }
    }

    func clear() {
        messages.removeAll()
        streamingText = ""
        errorText = nil
    }
}

struct ChatView: View {
    @ObservedObject var model: ChatModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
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
                .frame(width: 180)
                Button("清空") { model.clear() }.font(.caption)
            }
            .padding(12)
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(model.messages.enumerated()), id: \.offset) { _, msg in
                            MessageBubble(message: msg)
                        }
                        if !model.streamingText.isEmpty {
                            MessageBubble(message: ChatMessage(role: .assistant, content: model.streamingText))
                        }
                        if let err = model.errorText {
                            Text(err).font(.caption).foregroundStyle(.red)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onChange(of: model.messages.count) { _ in
                    proxy.scrollTo(model.messages.count, anchor: .bottom)
                }
            }
            Divider()
            HStack(spacing: 8) {
                TextField("问点什么…（↵ 发送）", text: $model.input, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...4)
                    .onSubmit { model.send() }
                Button {
                    model.send()
                } label: {
                    Image(systemName: model.isStreaming ? "ellipsis.circle" : "arrow.up.circle.fill")
                        .font(.title2)
                }
                .buttonStyle(.plain)
                .disabled(model.isStreaming)
            }
            .padding(12)
        }
        .background(.regularMaterial)
    }
}

struct MessageBubble: View {
    let message: ChatMessage
    var body: some View {
        HStack {
            if message.role == .user { Spacer(minLength: 40) }
            Text(message.content)
                .font(.callout)
                .textSelection(.enabled)
                .padding(10)
                .background(message.role == .user ? Color.accentColor.opacity(0.2) : Color.gray.opacity(0.12),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            if message.role != .user { Spacer(minLength: 40) }
        }
    }
}