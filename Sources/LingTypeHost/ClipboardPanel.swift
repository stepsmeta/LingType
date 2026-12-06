import AppKit
import Foundation
import SwiftUI
import ClipboardKit

/// 剪贴板历史浮窗（⌃⌥V）：左列表 + 右富预览、搜索、类型过滤、Pin，对标 Raycast/Paste。
final class ClipboardPanel {
    private let panel: FloatingPanel
    private let store: ClipboardStore
    private var isVisible = false

    init(store: ClipboardStore) {
        self.store = store
        panel = FloatingPanel(width: 760, height: 500, allowsKey: true)
        panel.contentView = NSHostingView(rootView: ClipboardPanelView(
            store: store,
            onPaste: { [weak self] entry in
                self?.hide()
                Self.paste(entry, store: store)
            },
            onClose: { [weak self] in self?.hide() }))
    }

    func toggle() { isVisible ? hide() : show() }
    func show() { isVisible = true; panel.present() }
    func hide() { isVisible = false; panel.orderOut(nil) }

    static func paste(_ entry: ClipboardEntry, store: ClipboardStore) {
        switch entry.kind {
        case .text, .rich:
            Paster.paste(text: entry.text)
        case .image:
            if let url = store.imageURL(for: entry), let data = try? Data(contentsOf: url) {
                Paster.paste(imageData: data)
            }
        case .file:
            Paster.pasteFiles(entry.filePaths)
        }
    }
}

struct ClipboardPanelView: View {
    @ObservedObject var store: ClipboardStore
    let onPaste: (ClipboardEntry) -> Void
    let onClose: () -> Void

    @State private var query = ""
    @State private var filter: ClipboardKind? = nil
    @State private var selectedID: UUID?

    private var filtered: [ClipboardEntry] {
        var list = store.entries
        if let filter { list = list.filter { $0.kind == filter } }
        if !query.isEmpty {
            list = list.filter { $0.displayText.localizedCaseInsensitiveContains(query)
                || $0.text.localizedCaseInsensitiveContains(query) }
        }
        return list.sorted { ($0.pinned ? 1 : 0, $0.date) > ($1.pinned ? 1 : 0, $1.date) }
    }

    private var selected: ClipboardEntry? {
        filtered.first { $0.id == selectedID } ?? filtered.first
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            HStack(spacing: 0) {
                listPane
                Divider()
                previewPane
            }
            Divider()
            bottomBar
        }
        .background(.regularMaterial)
        .onChange(of: filtered.map(\.id)) { ids in
            if selectedID == nil || !ids.contains(selectedID!) { selectedID = ids.first }
        }
        .background(shortcuts)
    }

    private var toolbar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                TextField("搜索剪贴板…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.callout)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))

            Picker("", selection: $filter) {
                Text("全部").tag(ClipboardKind?.none)
                ForEach(ClipboardKind.allCases, id: \.self) { k in
                    Text(k.label).tag(ClipboardKind?.some(k))
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 260)
            .keyboardShortcut("p", modifiers: .command)

            if filtered.contains(where: \.pinned) {
                Label("\(filtered.filter(\.pinned).count)", systemImage: "pin.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .labelStyle(.titleAndIcon)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.thinMaterial)
    }

    private var bottomBar: some View {
        HStack {
            Text("↵ 粘贴 · ⌘⇧P Pin · ⌘⌫ 删除 · esc 关闭")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Button("清空") { store.clear() }
                .buttonStyle(.borderless)
                .font(.caption)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.thinMaterial)
    }

    private var listPane: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                ForEach(filtered) { entry in
                    row(entry)
                }
            }
            .padding(8)
        }
        .frame(width: 340)
    }

    private func row(_ entry: ClipboardEntry) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon(for: entry.kind))
                .font(.callout)
                .frame(width: 18)
                .foregroundStyle(selected?.id == entry.id ? Color.accentColor : .secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.displayText)
                    .lineLimit(1)
                    .font(.callout)
                HStack(spacing: 6) {
                    Text(entry.date, style: .relative)
                    if let app = entry.sourceApp, !app.isEmpty {
                        Text(app).lineLimit(1)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if entry.pinned {
                Image(systemName: "pin.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .contentShape(RoundedRectangle(cornerRadius: 8))
        .background(selected?.id == entry.id ? Color.accentColor.opacity(0.18) : .clear,
                    in: RoundedRectangle(cornerRadius: 8))
        .onTapGesture {
            if selectedID == entry.id { onPaste(entry) } else { selectedID = entry.id }
        }
        .contextMenu {
            Button(entry.pinned ? "取消 Pin" : "Pin") { store.togglePin(entry.id) }
            Button("删除") { store.delete(entry.id) }
        }
    }

    private var previewPane: some View {
        Group {
            if let entry = selected {
                switch entry.kind {
                case .image:
                    if let url = store.imageURL(for: entry),
                       let img = NSImage(contentsOf: url) {
                        Image(nsImage: img).resizable().scaledToFit().padding(12)
                    } else {
                        Text("图片不可用").foregroundStyle(.secondary)
                    }
                case .file:
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(entry.filePaths, id: \.self) { p in
                                Label((p as NSString).lastPathComponent, systemImage: "doc")
                                    .font(.callout)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                    }
                case .text, .rich:
                    ScrollView {
                        Text(entry.text)
                            .font(entry.kind == .text ? .system(.callout, design: .monospaced) : .callout)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                    }
                }
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "doc.on.clipboard")
                        .font(.title2)
                        .foregroundStyle(.tertiary)
                    Text("选择一条记录")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.thinMaterial)
    }

    private var shortcuts: some View {
        Group {
            Button("") { if let s = selected { onPaste(s) } }
                .keyboardShortcut(.return, modifiers: [])
            Button("") { if let id = selected?.id { store.togglePin(id) } }
                .keyboardShortcut("p", modifiers: [.command, .shift])
            Button("") { if let id = selected?.id { store.delete(id) } }
                .keyboardShortcut(.delete, modifiers: [.command])
            Button("") { onClose() }
                .keyboardShortcut(.cancelAction)
        }
        .opacity(0)
        .frame(width: 0, height: 0)
    }

    private func icon(for kind: ClipboardKind) -> String {
        switch kind {
        case .text: return "doc.text"
        case .rich: return "doc.richtext"
        case .image: return "photo"
        case .file: return "folder"
        }
    }
}