import SwiftUI

@main
struct LingTypeHostApp: App {
    @NSApplicationDelegateAdaptor(HostAppDelegate.self) private var appDelegate

    /// 品牌菜单栏图标（template，自动适配深浅色）
    private var menuIcon: NSImage? {
        guard let url = Bundle.main.url(forResource: "MenuIcon", withExtension: "png"),
              let image = NSImage(contentsOf: url) else { return nil }
        image.size = NSSize(width: 22, height: 22)
        image.isTemplate = true
        return image
    }

    var body: some Scene {
        MenuBarExtra {
            HostPanelView(coordinator: appDelegate.coordinator)
        } label: {
            if let icon = menuIcon {
                Image(nsImage: icon)
            } else {
                Image(systemName: "keyboard")
            }
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(providers: appDelegate.coordinator.providers,
                         voiceModes: appDelegate.coordinator.voiceModes,
                         hotkeys: appDelegate.coordinator.hotkeys)
        }
    }
}