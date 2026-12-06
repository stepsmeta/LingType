import AVFoundation
import Speech

/// 本地语音听写引擎：SFSpeechRecognizer 设备端（on-device）流式识别，全离线。
/// 选用成熟 API 而非 SpeechAnalyzer：后者在部分 macOS 26 构建上资产状态不稳定、
/// 且会在内部 precondition 陷阱（SIGTRAP）直接带崩进程。
/// 本引擎运行于隔离子进程（LingTypeDictationHelper），双重保险。
public final class DictationEngine {
    public var onPartial: ((String) -> Void)?
    public var onFinal: ((String) -> Void)?
    public var onError: ((String) -> Void)?

    private let audioEngine = AVAudioEngine()
    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var latestText = ""
    public private(set) var isRunning = false

    public init() {}

    public func start(localeIdentifier: String = "zh-CN",
                      contextualStrings: [String] = []) async {
        guard !isRunning else { return }
        do {
            let granted = await AVCaptureDevice.requestAccess(for: .audio)
            guard granted else { onError?("未获得麦克风权限"); return }
            let auth = await withCheckedContinuation { cont in
                SFSpeechRecognizer.requestAuthorization { cont.resume(returning: $0) }
            }
            guard auth == .authorized else { onError?("未获得语音识别权限"); return }

            guard let rec = SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier)),
                  rec.isAvailable else {
                onError?("不支持的语言或识别器不可用：\(localeIdentifier)")
                return
            }
            guard rec.supportsOnDeviceRecognition else {
                onError?("该语言暂不支持设备端离线识别：\(localeIdentifier)")
                return
            }

            let req = SFSpeechAudioBufferRecognitionRequest()
            req.shouldReportPartialResults = true
            req.requiresOnDeviceRecognition = true
            if !contextualStrings.isEmpty { req.contextualStrings = contextualStrings }

            latestText = ""
            recognizer = rec
            request = req
            task = rec.recognitionTask(with: req) { [weak self] result, error in
                guard let self else { return }
                if let result {
                    self.latestText = result.bestTranscription.formattedString
                    self.onPartial?(self.latestText)
                }
                if let error {
                    self.onError?("识别中断：\(error.localizedDescription)")
                }
            }

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
                self?.request?.append(buffer)
            }
            audioEngine.prepare()
            try audioEngine.start()
            isRunning = true
        } catch {
            onError?("启动失败：\(error.localizedDescription)")
            await stop()
        }
    }

    public func stop() async {
        guard isRunning || task != nil else { return }
        isRunning = false
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        // 给定稿一点时间到达；超时则用最近一次 partial
        try? await Task.sleep(nanoseconds: 600_000_000)
        task?.cancel()
        task = nil
        request = nil
        recognizer = nil
        let final = latestText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !final.isEmpty { onFinal?(final) }
    }
}