import Foundation
import VoiceKit

// 听写隔离子进程： stdin 收 start/stop 指令，stdout 输出 JSON 行事件。
// Speech 框架若发生内部陷阱（SIGTRAP），只终止本子进程，宿主 App 保持存活。
func emit(_ obj: [String: String]) {
    if let data = try? JSONSerialization.data(withJSONObject: obj),
       let line = String(data: data, encoding: .utf8) {
        FileHandle.standardOutput.write(Data((line + "\n").utf8))
    }
}

@available(macOS 26.0, *)
func runHelper() {
    let engine = DictationEngine()
    engine.onPartial = { emit(["t": "partial", "text": $0]) }
    engine.onFinal = { emit(["t": "final", "text": $0]) }
    engine.onError = { emit(["t": "error", "msg": $0]) }

    emit(["t": "ready"])

    Thread {
        while let line = readLine(strippingNewline: true) {
            let parts = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            switch parts.first {
            case "start":
                let locale = parts.count > 1 ? parts[1] : "zh-CN"
                var hotwords: [String] = []
                if parts.count > 2, let data = parts[2].data(using: .utf8),
                   let arr = try? JSONSerialization.jsonObject(with: data) as? [String] {
                    hotwords = arr
                }
                Task { await engine.start(localeIdentifier: locale, contextualStrings: hotwords) }
            case "stop":
                Task {
                    await engine.stop()
                    emit(["t": "done"])
                    exit(0)
                }
            default:
                break
            }
        }
        // stdin 关闭（宿主退出）→ 收尾退出
        Task { await engine.stop(); exit(0) }
    }.start()

    RunLoop.main.run()
}

if #available(macOS 26.0, *) {
    runHelper()
} else {
    emit(["t": "error", "msg": "需要 macOS 26+"])
    exit(1)
}