import Foundation
import LingTypeCore
import LingTypeAI

/// 宿主侧 XPC 服务：IME 的 L1 AI 请求入口，背后是本地 MLX 引擎。
/// 所有调用异步执行；引擎未就绪/失败时返回安全兜底，IME 永不阻塞。
final class InferenceServer: NSObject, NSXPCListenerDelegate, LingTypeInferenceService {
    private var listener: NSXPCListener?

    func start() {
        let listener = NSXPCListener(machServiceName: LingTypeXPC.serviceName)
        listener.delegate = self
        listener.resume()
        self.listener = listener
        NSLog("LingType inference XPC listening: \(LingTypeXPC.serviceName)")
    }

    func listener(_ listener: NSXPCListener,
                  shouldAcceptNewConnection newConnection: NSXPCConnection) -> Bool {
        newConnection.exportedInterface = NSXPCInterface(with: LingTypeInferenceService.self)
        newConnection.exportedObject = self
        newConnection.resume()
        return true
    }

    // MARK: - LingTypeInferenceService

    func rerankCandidates(_ candidates: [String], context: String,
                          compositionID: Int, reply: @escaping ([String]) -> Void) {
        Task {
            let ranked = await LocalMLXEngine.shared.rerank(candidates: candidates, context: context)
            reply(ranked)
        }
    }

    func predictNext(context: String, compositionID: Int,
                     reply: @escaping ([String]) -> Void) {
        Task {
            let predictions = await LocalMLXEngine.shared.predictNext(context: context)
            reply(predictions)
        }
    }

    func correctSentence(_ text: String, reply: @escaping (String?) -> Void) {
        Task {
            let corrected = await LocalMLXEngine.shared.correctSentence(text)
            reply(corrected)
        }
    }

    func askInline(prompt: String, context: String, reply: @escaping (String?) -> Void) {
        Task {
            let answer = await LocalMLXEngine.shared.askInline(prompt: prompt, context: context)
            reply(answer)
        }
    }
}