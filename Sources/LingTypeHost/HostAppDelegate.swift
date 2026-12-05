import AppKit
import ServiceManagement
import LingTypeAI

final class HostAppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = HostCoordinator()
    private let inferenceServer = InferenceServer()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        // 开机自启（装完即常驻，热键随时可用）
        try? SMAppService.mainApp.register()
        inferenceServer.start()
        coordinator.start()
        // 登录即预热本地模型（消化 Metal 冷启动）
        Task { await LocalMLXEngine.shared.warmup() }
    }
}