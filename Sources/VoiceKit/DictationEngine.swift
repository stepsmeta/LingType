import AVFoundation
import Speech

/// 本地语音听写引擎（macOS 26 SpeechAnalyzer + SpeechTranscriber，系统模型，全离线）。
/// 流式渐进出字（volatile），停止后 finalize 得到定稿。
@available(macOS 26.0, *)
public final class DictationEngine {
    public var onPartial: ((String) -> Void)?
    public var onFinal: ((String) -> Void)?
    public var onError: ((String) -> Void)?

    private let audioEngine = AVAudioEngine()
    private var analyzer: SpeechAnalyzer?
    private var inputContinuation: AsyncStream<AnalyzerInput>.Continuation?
    private var resultsTask: Task<Void, Never>?
    private var latestText = ""
    public private(set) var isRunning = false

    public init() {}

    public func start(localeIdentifier: String = "zh-CN",
                      contextualStrings: [String] = []) async {
        guard !isRunning else { return }
        do {
            // 麦克风权限
            let granted = await AVCaptureDevice.requestAccess(for: .audio)
            guard granted else { onError?("未获得麦克风权限"); return }

            let locale = Locale(identifier: localeIdentifier)
            guard let supported = await SpeechTranscriber.supportedLocale(equivalentTo: locale) else {
                onError?("不支持的语言：\(localeIdentifier)")
                return
            }
            let transcriber = SpeechTranscriber(locale: supported, preset: .progressiveTranscription)

            // 模型资产：未安装则下载（系统托管，跨 App 共享）
            let status = await AssetInventory.status(forModules: [transcriber])
            if status < .installed {
                if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
                    try await request.downloadAndInstall()
                }
            }

            let analyzer = SpeechAnalyzer(modules: [transcriber])
            // 个人词库热词注入（专有名词识别率）
            if !contextualStrings.isEmpty {
                let context = AnalysisContext()
                context.contextualStrings[.general] = contextualStrings
                try await analyzer.setContext(context)
            }
            self.analyzer = analyzer
            latestText = ""

            let inputSequence = AsyncStream<AnalyzerInput> { continuation in
                self.inputContinuation = continuation
            }
            try await analyzer.start(inputSequence: inputSequence)

            resultsTask = Task { [weak self] in
                do {
                    for try await result in transcriber.results {
                        let text = String(result.text.characters)
                        self?.latestText = text
                        self?.onPartial?(text)
                    }
                } catch {
                    self?.onError?("识别中断：\(error.localizedDescription)")
                }
            }

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
                self?.inputContinuation?.yield(AnalyzerInput(buffer: buffer))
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
        guard isRunning || analyzer != nil else { return }
        isRunning = false
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        inputContinuation?.finish()
        inputContinuation = nil
        try? await analyzer?.finalizeAndFinishThroughEndOfInput()
        await resultsTask?.value
        resultsTask = nil
        analyzer = nil
        let final = latestText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !final.isEmpty { onFinal?(final) }
    }
}