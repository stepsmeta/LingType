import AppKit
import SwiftUI

/// 自绘候选窗（不用 IMKCandidates）。Fire + macSKK 杂交配方：
/// borderless + nonactivating，不抢焦点；macOS 26 Glass / 旧系统 hudWindow 材质。
final class CandidatesPanel: NSPanel {
    private let model = CandidatesModel()

    init() {
        super.init(contentRect: .zero,
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        hidesOnDeactivate = false
        setAccessibilityElement(false)

        let host = NSHostingView(rootView: CandidatesView(model: model))
        host.translatesAutoresizingMaskIntoConstraints = false
        let container = NSView()
        container.addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            host.topAnchor.constraint(equalTo: container.topAnchor),
            host.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        contentView = container
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func show(candidates: [String], near cursorRect: NSRect) {
        model.candidates = candidates
        let width: CGFloat = 280
        let height = CGFloat(min(candidates.count, 9)) * 28 + 12
        var origin = NSPoint(x: cursorRect.minX, y: cursorRect.minY - height - 4)
        // 屏幕边缘夹取/上翻
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(cursorRect.origin) })
            ?? NSScreen.main {
            let frame = screen.visibleFrame
            if origin.y < frame.minY { origin.y = cursorRect.maxY + 4 }
            origin.x = min(max(origin.x, frame.minX), frame.maxX - width)
        }
        setFrame(NSRect(origin: origin, size: CGSize(width: width, height: height)), display: true)
        orderFront(nil)
    }

    func hide() {
        orderOut(nil)
    }
}

final class CandidatesModel: ObservableObject {
    @Published var candidates: [String] = []
}

struct CandidatesView: View {
    @ObservedObject var model: CandidatesModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(model.candidates.prefix(9).enumerated()), id: \.offset) { index, text in
                HStack(spacing: 8) {
                    Text("\(index + 1).")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Text(text)
                        .font(.system(size: 15))
                    Spacer()
                }
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(index == 0 ? Color.accentColor.opacity(0.2) : .clear)
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MaterialBackground())
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// macOS 26 Liquid Glass / 旧系统 hudWindow 材质双轨（Squirrel 范式）。
struct MaterialBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.style = .regular
            glass.cornerRadius = 10
            return glass
        }
        let effect = NSVisualEffectView()
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        return effect
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}