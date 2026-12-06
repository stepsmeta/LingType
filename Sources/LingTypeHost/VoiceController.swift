import AppKit
import SwiftUI
import VoiceKit
import LingTypeAI

/// 语音听写编排：Push-to-talk → 流式识别 → 本地 LLM 润色（去口水词/混排）→ 光标处落字。
@available(macOS 26.0, *)
final class VoiceController {
    private let engine = DictationClient()
    private let overlay = VoiceOverlay()
    private let modeStore: VoiceModeStore
    private var targetPid: pid_t?
    private var activeMode: VoiceMode?

    init(modeStore: VoiceModeStore) {
        self.modeStore = modeStore
        engine.onPartial = { [weak self] text in
            DispatchQueue.main.async { self?.overlay.update(text: text.isEmpty ? "聆听中…" : text) }
        }
        engine.onFinal = { [weak self] text in
            guard let self else { return }
            let mode = self.activeMode
            Task {
                // 本地 LLM 润色：去口水词/补标点/专有名词大小写；失败回退原文
                let polished = await LocalMLXEngine.shared.polishDictation(text, tone: mode?.tone ?? "")
                // 确定性兜底：即使模型不可用 / 漏删，也保证去口语词 + 中英数空格
                let final = TextPolish.normalizeCJKSpacing(TextPolish.stripFillers(polished ?? text))
                await MainActor.run {
                    self.overlay.hide()
                    self.inject(final)
                }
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

    /// 按住说话开始
    func beginPushToTalk() {
        guard !engine.isRunning else { return }
        let app = NSWorkspace.shared.frontmostApplication
        targetPid = app?.processIdentifier
        activeMode = modeStore.resolve(bundleID: app?.bundleIdentifier)
        overlay.show(mode: activeMode?.name ?? "听写")
        engine.start(contextualStrings: modeStore.hotwords)
    }

    /// 松开结束（触发定稿 → 润色 → 落字）
    func endPushToTalk() {
        engine.stop()
    }

    private func inject(_ text: String) {
        guard !text.isEmpty else { return }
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
        panel = FloatingPanel(width: 460, height: 64, allowsKey: false)
        panel.contentView = NSHostingView(rootView: VoiceOverlayView(model: model))
        panel.level = .screenSaver
    }

    func show(mode: String) {
        model.text = "🎙 聆听中…（\(mode)）"
        guard let screen = NSScreen.main else { return }
        let f = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(x: f.midX - 230, y: f.minY + 60))
        panel.orderFront(nil)
    }

    func update(text: String) { model.text = "🎙 " + text }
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