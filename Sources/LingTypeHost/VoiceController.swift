import AppKit
import SwiftUI
import VoiceKit

/// 语音听写编排：热键 toggle → 聆听浮条 → 定稿 → 光标处落字（三级降级第一级）。
@available(macOS 26.0, *)
final class VoiceController {
    private let engine = DictationEngine()
    private let overlay = VoiceOverlay()
    private var targetPid: pid_t?

    init() {
        engine.onPartial = { [weak self] text in
            DispatchQueue.main.async { self?.overlay.update(text: text.isEmpty ? "聆听中…" : text) }
        }
        engine.onFinal = { [weak self] text in
            DispatchQueue.main.async {
                self?.overlay.hide()
                self?.inject(text)
            }
        }
        engine.onError = { [weak self] message in
            DispatchQueue.main.async {
                self?.overlay.hide()
                self?.notify("听写失败", message)
            }
        }
    }

    var isRunning: Bool { engine.isRunning }

    func toggle() {
        if engine.isRunning {
            Task { await engine.stop() }
        } else {
            // 按下热键瞬间抓取目标进程（转写期间用户可能切 App）
            targetPid = NSWorkspace.shared.frontmostApplication?.processIdentifier
            overlay.show()
            Task { await engine.start() }
        }
    }

    private func inject(_ text: String) {
        guard let pid = targetPid,
              let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated else {
            copyToClipboard(text)
            return
        }
        if TextInjector.hasAccessibilityPermission {
            TextInjector.type(text: text, toPid: pid)
        } else {
            copyToClipboard(text)
            notify("已复制到剪贴板", "授予辅助功能权限后可自动落字到光标处")
        }
    }

    private func copyToClipboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    private func notify(_ title: String, _ body: String) {
        let n = NSUserNotification()
        n.title = title
        n.informativeText = body
        NSUserNotificationCenter.default.deliver(n)
    }
}

/// 屏幕底部聆听状态浮条（nonactivating，不抢焦点）。
@available(macOS 26.0, *)
final class VoiceOverlay {
    private let panel: FloatingPanel
    private let model = VoiceOverlayModel()

    init() {
        panel = FloatingPanel(width: 420, height: 64, allowsKey: false)
        panel.contentView = NSHostingView(rootView: VoiceOverlayView(model: model))
        panel.level = .screenSaver
    }

    func show() {
        model.text = "聆听中…"
        guard let screen = NSScreen.main else { return }
        let f = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(x: f.midX - 210, y: f.minY + 60))
        panel.orderFront(nil)
    }

    func update(text: String) { model.text = text }
    func hide() { panel.orderOut(nil) }
}

final class VoiceOverlayModel: ObservableObject {
    @Published var text = "聆听中…"
}

struct VoiceOverlayView: View {
    @ObservedObject var model: VoiceOverlayModel
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform")
                .foregroundStyle(.red)
                .symbolEffect(.variableColor.iterative, isActive: true)
            Text(model.text)
                .lineLimit(2)
                .font(.callout)
            Spacer()
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(6)
    }
}