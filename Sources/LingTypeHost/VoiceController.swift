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
    /// 已实时注入的 provisional 文本；每次 partial 用它做"选中-替换"，定稿时换成润色结果。
    private var provisional = ""
    private var didPromptAX = false

    init(modeStore: VoiceModeStore) {
        self.modeStore = modeStore
        engine.onPartial = { [weak self] text in
            DispatchQueue.main.async {
                guard let self else { return }
                self.overlay.update(text: text.isEmpty ? "聆听中…" : text)
                self.liveInsert(text)
            }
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
                    self.commitFinal(final)
                }
            }
        }
        engine.onError = { [weak self] message in
            DispatchQueue.main.async {
                guard let self else { return }
                self.liveInsert("")          // 清掉已注入的半成品
                self.provisional = ""
                self.overlay.hide()
                self.notify("听写失败", message)
            }
        }
    }

    var isRunning: Bool { engine.isRunning }

    /// 按住说话开始：录制指示器锚定光标/输入框，识别文字实时落入。
    func beginPushToTalk() {
        guard !engine.isRunning else { return }
        let app = NSWorkspace.shared.frontmostApplication
        targetPid = app?.processIdentifier
        activeMode = modeStore.resolve(bundleID: app?.bundleIdentifier)
        provisional = ""
        // 光标定位 + 实时落字依赖辅助功能。每次启动只弹一次系统授权；
        // 若已授权仍无效（列表中带蓝锁=二进制更新后需重新确认），给明确修复指引。
        if !TextInjector.hasAccessibilityPermission {
            if !didPromptAX {
                didPromptAX = true
                TextInjector.promptForAccessibility()
            } else {
                notify("辅助功能未生效",
                       "在 系统设置→隐私与安全性→辅助功能 中，把 LingType 开关关闭再打开（图标带蓝锁表示需重新确认），或移除后用 + 重新添加 /Applications/LingType.app。")
            }
        }
        overlay.show(mode: activeMode?.name ?? "听写", near: CaretLocator.rect())
        engine.start(contextualStrings: modeStore.hotwords)
    }

    /// 松开结束（触发定稿 → 润色 → 替换 provisional）
    func endPushToTalk() {
        engine.stop()
    }

    /// 实时流式落字：用新 partial 替换上一段 provisional。
    private func liveInsert(_ text: String) {
        guard let pid = targetPid,
              let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated,
              TextInjector.hasAccessibilityPermission else { return }
        TextInjector.replaceProvisional(text, previous: provisional, toPid: pid)
        provisional = text
    }

    /// 定稿：润色结果替换 provisional；无辅助功能权限时降级剪贴板。
    private func commitFinal(_ text: String) {
        overlay.hide()
        guard let pid = targetPid,
              let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated,
              TextInjector.hasAccessibilityPermission else {
            provisional = ""
            if !text.isEmpty {
                copyToClipboard(text)
                notify("已复制到剪贴板", "授予辅助功能权限后可实时落字到光标处")
            }
            return
        }
        TextInjector.replaceProvisional(text, previous: provisional, toPid: pid)
        provisional = ""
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

    /// 锚定光标/输入框上方；拿不到光标时退化为屏幕底部居中。
    func show(mode: String, near caret: CGRect? = nil) {
        model.text = "🎙 聆听中…（\(mode)）"
        guard let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let size = caret == nil ? NSSize(width: 460, height: 64) : NSSize(width: 320, height: 44)
        var origin: NSPoint
        if let caret {
            // AX 矩形为屏幕左上原点；换算为 NS 左下原点，置于光标上方 8pt
            let caretTopNS = screen.frame.height - caret.minY
            var x = caret.midX - size.width / 2
            var y = caretTopNS + 8
            x = min(max(x, visible.minX + 8), visible.maxX - size.width - 8)
            y = min(y, visible.maxY - size.height - 8)
            origin = NSPoint(x: x, y: y)
        } else {
            origin = NSPoint(x: visible.midX - size.width / 2, y: visible.minY + 60)
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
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