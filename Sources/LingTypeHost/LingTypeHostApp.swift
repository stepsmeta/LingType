import SwiftUI

@main
struct LingTypeHostApp: App {
    @NSApplicationDelegateAdaptor(HostAppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("LingType", systemImage: "keyboard.badge.ellipsis") {
            HostPanelView(coordinator: appDelegate.coordinator)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(providers: appDelegate.coordinator.providers,
                         voiceModes: appDelegate.coordinator.voiceModes)
        }
    }
}