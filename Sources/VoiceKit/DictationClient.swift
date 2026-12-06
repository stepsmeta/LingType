import Foundation

/// 宿主侧听写客户端：通过子进程运行 SpeechAnalyzer，隔离 Apple Speech 框架的内部陷阱。
/// 子进程崩溃时宿主仅收到错误回调，不会随之退出。
public final class DictationClient {
    public var onPartial: ((String) -> Void)?
    public var onFinal: ((String) -> Void)?
    public var onError: ((String) -> Void)?
    public private(set) var isRunning = false

    private var process: Process?
    private var stdinPipe: Pipe?
    private var intentionalStop = false

    public init() {}

    private func helperURL() -> URL? {
        var candidates: [URL] = [
            Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/LingTypeDictationHelper"),
            URL(fileURLWithPath: ".build/release/LingTypeDictationHelper"),
            URL(fileURLWithPath: ".build/debug/LingTypeDictationHelper"),
        ]
        if let exe = Bundle.main.executableURL {
            candidates.insert(exe.deletingLastPathComponent().appendingPathComponent("LingTypeDictationHelper"), at: 1)
        }
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    public func start(localeIdentifier: String = "zh-CN", contextualStrings: [String] = []) {
        guard !isRunning else { return }
        guard let url = helperURL() else {
            onError?("听写组件缺失（LingTypeDictationHelper）")
            return
        }
        let p = Process()
        p.executableURL = url
        let inPipe = Pipe(), outPipe = Pipe()
        p.standardInput = inPipe
        p.standardOutput = outPipe
        p.standardError = FileHandle.nullDevice
        intentionalStop = false
        p.terminationHandler = { [weak self] proc in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isRunning = false
                self.process = nil
                if !self.intentionalStop && proc.terminationStatus != 0 {
                    self.onError?("听写进程异常退出（已隔离，主程序不受影响）。可重试或检查语音模型。")
                }
            }
        }
        do { try p.run() } catch {
            onError?("无法启动听写进程：\(error.localizedDescription)")
            return
        }
        process = p
        stdinPipe = inPipe
        isRunning = true

        Thread { [weak self] in
            let handle = outPipe.fileHandleForReading
            while let line = String(data: handle.availableData, encoding: .utf8), !line.isEmpty {
                for raw in line.split(separator: "\n") {
                    guard let data = raw.data(using: .utf8),
                          let obj = try? JSONSerialization.jsonObject(with: data) as? [String: String],
                          let t = obj["t"] else { continue }
                    DispatchQueue.main.async {
                        switch t {
                        case "partial": self?.onPartial?(obj["text"] ?? "")
                        case "final": self?.onFinal?(obj["text"] ?? "")
                        case "error": self?.onError?(obj["msg"] ?? "听写错误")
                        default: break
                        }
                    }
                }
            }
        }.start()

        let hotwords = (try? JSONSerialization.data(withJSONObject: contextualStrings))
            .flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
        send("start\t\(localeIdentifier)\t\(hotwords)")
    }

    public func stop() {
        guard isRunning else { return }
        intentionalStop = true
        send("stop")
        // 子进程会自行收尾退出；超时兜底 kill，避免残留
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self, let p = self.process, p.isRunning else { return }
            p.terminate()
        }
    }

    private func send(_ line: String) {
        stdinPipe?.fileHandleForWriting.write(Data((line + "\n").utf8))
    }
}