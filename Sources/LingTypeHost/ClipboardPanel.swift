import AppKit
import Foundation
import SwiftUI
import ClipboardKit

/// 剪贴板历史浮窗（⌘⇧V）：输入即搜、回车粘贴、⌘⌫ 删除。
final class ClipboardPanel {
    private let panel: FloatingPanel
    private let store: ClipboardStore
    private var isVisible = false

    init(store: ClipboardStore) {
        self.store = store
        panel = FloatingPanel(width: 520, height: 420, allowsKey: true)
        panel.contentView = NSHostingView(rootView: ClipboardPanelView(store: store, onPaste: { [weak self] text in
            self?.hide()
            Paster.paste(text: text)
        }))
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

struct ClipboardPanelView: View {
    @ObservedObject var store: ClipboardStore
    let onPaste: (String) -> Void
    @State private var query = ""

    private var filtered: [ClipboardEntry] {
        query.isEmpty ? store.entries : store.entries.filter { $0.text.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("搜索剪贴板历史…", text: $query)
                    .textFieldStyle(.plain)
                    .onSubmit {
                        if let first = filtered.first { onPaste(first.text) }
                    }
                Text("\(filtered.count)").font(.caption).foregroundStyle(.secondary)
            }
            .padding(12)
            Divider()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(filtered) { entry in
                        Button {
                            onPaste(entry.text)
                        } label: {
                            HStack {
                                Text(entry.text)
                                    .lineLimit(2)
                                    .font(.callout)
                                    .multilineTextAlignment(.leading)
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("删除") { store.delete(entry.id) }
                        }
                    }
                }
            }
            Divider()
            HStack {
                Text("↵ 粘贴 · ⌘⌫ 删除 · esc 关闭").font(.caption2).foregroundStyle(.secondary)
                Spacer()
                Button("清空") { store.clear() }.font(.caption)
            }
            .padding(8)
        }
        .background(.regularMaterial)
    }
}