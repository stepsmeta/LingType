import Foundation

/// IME ↔ 宿主 App 的命名 Mach XPC 协议。
/// 铁律：IME 的 handle() 是宿主 App 同步等待的热路径，这里的调用必须全部异步、
/// 带超时（80ms 放弃）与 compositionID 版本号（过期结果丢弃）。
@objc public protocol LingTypeInferenceService {
    /// 候选语义重排（L1）
    func rerankCandidates(_ candidates: [String], context: String,
                          compositionID: Int,
                          reply: @escaping ([String]) -> Void)
    /// 下一词联想
    func predictNext(context: String, compositionID: Int,
                     reply: @escaping ([String]) -> Void)
    /// 整句纠错
    func correctSentence(_ text: String, reply: @escaping (String?) -> Void)
    /// 输入中按 `=` 问 AI
    func askInline(prompt: String, context: String, reply: @escaping (String?) -> Void)
}

public enum LingTypeXPC {
    /// 宿主注册的 Mach 服务名（IME 侧需 mach-lookup 临时例外）
    public static let serviceName = "com.lingtype.host.Services"
    /// IMK 连接名（IME 侧需 mach-register 临时例外；与 Info.plist InputMethodConnectionName 一致）
    public static let imeConnectionName = "LingType_Connection"
    /// App Group（个人词库/设置共享容器）
    public static let appGroupID = "group.com.lingtype.shared"
    /// LLM 重排超时预算：超时立即放弃，传统候选保底。
    /// 实测稳态 TTFT 53–103ms + 生成 ~10 token，整轮约 150–300ms，故预算 400ms；
    /// 传统候选始终先上屏，AI 结果晚到异步刷新，不阻塞按键。
    public static let rerankTimeoutMs = 400
}