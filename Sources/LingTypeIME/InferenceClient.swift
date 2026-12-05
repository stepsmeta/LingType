import Foundation
import LingTypeCore

/// IME 侧 XPC 客户端：连接宿主推理服务。
/// 铁律：异步 + 80ms 超时回退传统候选原序 + compositionID 版本号防过期覆盖。
/// 宿主未启动/崩溃时静默回退，打字永不阻塞。
final class InferenceClient {
    static let shared = InferenceClient()
    private var connection: NSXPCConnection?

    private func proxy() -> LingTypeInferenceService? {
        if connection == nil {
            let c = NSXPCConnection(machServiceName: LingTypeXPC.serviceName)
            c.remoteObjectInterface = NSXPCInterface(with: LingTypeInferenceService.self)
            c.resume()
            connection = c
        }
        return connection?.remoteObjectProxyWithErrorHandler { _ in } as? LingTypeInferenceService
    }

    /// 候选重排。超时或失败一律回退原序（fallback）。
    func rerank(_ candidates: [String], context: String, compositionID: Int,
                completion: @escaping ([String]) -> Void) {
        let lock = NSLock()
        var done = false
        let finish: ([String]) -> Void = { result in
            lock.lock(); defer { lock.unlock() }
            if done { return }
            done = true
            completion(result)
        }
        guard let proxy = proxy() else { finish(candidates); return }

        // 超时回退：LLM 未在预算内返回 → 立即用传统候选
        DispatchQueue.global().asyncAfter(
            deadline: .now() + .milliseconds(LingTypeXPC.rerankTimeoutMs)) {
            finish(candidates)
        }
        proxy.rerankCandidates(candidates, context: context, compositionID: compositionID) { ranked in
            finish(ranked)
        }
    }

    /// 输入流内 `=` 问答（用户主动触发，允许秒级等待；20s 超时兜底）。
    func askInline(prompt: String, context: String, completion: @escaping (String?) -> Void) {
        let lock = NSLock()
        var done = false
        let finish: (String?) -> Void = { result in
            lock.lock(); defer { lock.unlock() }
            if done { return }
            done = true
            completion(result)
        }
        guard let proxy = proxy() else { finish(nil); return }
        DispatchQueue.global().asyncAfter(deadline: .now() + 20) { finish(nil) }
        proxy.askInline(prompt: prompt, context: context) { answer in
            finish(answer)
        }
    }
}