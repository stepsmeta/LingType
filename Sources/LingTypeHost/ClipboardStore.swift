import Foundation
import Combine
import ClipboardKit

/// SwiftUI 可观察的剪贴板历史包装。
final class ClipboardStore: ObservableObject {
    @Published private(set) var entries: [ClipboardEntry] = []
    private let monitor = ClipboardMonitor()

    func start() {
        monitor.onChange = { [weak self] in
            self?.entries = self?.monitor.history ?? []
        }
        monitor.start()
    }

    func stop() { monitor.stop() }
    func delete(_ id: UUID) { monitor.delete(id) }
    func clear() { monitor.clear() }
}