import AppKit
import InputMethodKit
import LingTypeEngine

/// 引擎全局生命周期放 AppDelegate，会话放 controller（Squirrel 分层范式）。
final class AppDelegate: NSObject, NSApplicationDelegate {
    let server: IMKServer
    let engine: InputEngine = DemoPinyinEngine()
    let candidatesPanel = CandidatesPanel()

    init(server: IMKServer) {
        self.server = server
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSLog("LingTypeIME launched")
    }
}