import AppKit
import LingTypeAI

final class HostAppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = HostCoordinator()
    private let inferenceServer = InferenceServer()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        inferenceServer.start()
        coordinator.start()
        // 登录即预热本地模型（消化 ~5s Metal 冷启动）
        Task { await LocalMLXEngine.shared.warmup() }
    }
}