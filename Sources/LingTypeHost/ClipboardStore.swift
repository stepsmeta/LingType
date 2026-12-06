import Foundation
import Combine
import AppKit
import ClipboardKit

/// 剪贴板持久化存储：JSON 元数据 + 图片文件，重启不丢；支持 Pin/去重/容量上限。
final class ClipboardStore: ObservableObject {
    @Published private(set) var entries: [ClipboardEntry] = []

    private let monitor = ClipboardMonitor()
    private let imagesDir: URL
    private let storeURL: URL
    private let maxEntries = 500

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let base = support.appendingPathComponent("LingType", isDirectory: true)
        imagesDir = base.appendingPathComponent("ClipboardImages", isDirectory: true)
        storeURL = base.appendingPathComponent("clipboard.json")
        try? FileManager.default.createDirectory(at: imagesDir, withIntermediateDirectories: true)
        load()
    }

    func start() {
        monitor.onCapture = { [weak self] capture in
            self?.add(capture)
        }
        monitor.start()
    }

    func stop() { monitor.stop() }

    // MARK: 写入

    private func add(_ capture: ClipboardCapture) {
        var entry: ClipboardEntry
        switch capture.kind {
        case .image:
            guard let data = capture.imageData else { return }
            let name = UUID().uuidString + ".png"
            try? data.write(to: imagesDir.appendingPathComponent(name))
            entry = ClipboardEntry(kind: .image, text: "", imageFileName: name,
                                   sourceApp: capture.sourceApp)
        case .file:
            entry = ClipboardEntry(kind: .file, text: "", filePaths: capture.filePaths,
                                   sourceApp: capture.sourceApp)
        default:
            entry = ClipboardEntry(kind: capture.kind, text: capture.text,
                                   sourceApp: capture.sourceApp)
        }

        // 去重：移除旧同签名条目（保留其 Pin 状态）
        var wasPinned = false
        if let idx = entries.firstIndex(where: { $0.signature == entry.signature }) {
            wasPinned = entries[idx].pinned
            removeImage(of: entries[idx])
            entries.remove(at: idx)
        }
        entry.pinned = wasPinned
        entries.insert(entry, at: 0)
        trim()
        save()
    }

    private func trim() {
        guard entries.count > maxEntries else { return }
        var kept: [ClipboardEntry] = []
        var unpinnedKept = 0
        for e in entries {
            if e.pinned || unpinnedKept < maxEntries {
                kept.append(e)
                if !e.pinned { unpinnedKept += 1 }
            } else {
                removeImage(of: e)
            }
        }
        entries = kept
    }

    // MARK: 操作

    func togglePin(_ id: UUID) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[i].pinned.toggle()
        save()
    }

    func delete(_ id: UUID) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        removeImage(of: entries[i])
        entries.remove(at: i)
        save()
    }

    func clear() {
        for e in entries where !e.pinned { removeImage(of: e) }
        entries.removeAll { !$0.pinned }
        save()
    }

    func imageURL(for entry: ClipboardEntry) -> URL? {
        guard let name = entry.imageFileName else { return nil }
        return imagesDir.appendingPathComponent(name)
    }

    private func removeImage(of entry: ClipboardEntry) {
        guard let name = entry.imageFileName else { return }
        try? FileManager.default.removeItem(at: imagesDir.appendingPathComponent(name))
    }

    // MARK: 持久化

    private func load() {
        guard let data = try? Data(contentsOf: storeURL),
              let saved = try? JSONDecoder().decode([ClipboardEntry].self, from: data) else { return }
        entries = saved.sorted { ($0.pinned ? 1 : 0, $0.date) > ($1.pinned ? 1 : 0, $1.date) }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: storeURL)
    }
}