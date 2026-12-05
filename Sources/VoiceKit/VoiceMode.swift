import Foundation

/// 听写模式：语气风格 + 可绑定到具体 App（对标 Superwhisper Modes）。
public struct VoiceMode: Codable, Identifiable, Equatable {
    public var id: String
    public var name: String
    public var tone: String
    public var appBundleID: String?

    public init(id: String, name: String, tone: String, appBundleID: String? = nil) {
        self.id = id
        self.name = name
        self.tone = tone
        self.appBundleID = appBundleID
    }

    public static let defaults: [VoiceMode] = [
        .init(id: "default", name: "智能润色", tone: ""),
        .init(id: "formal", name: "正式", tone: "正式的书面"),
        .init(id: "casual", name: "随意", tone: "口语化、轻松随意的"),
        .init(id: "code", name: "技术", tone: "面向程序员的书面，保留代码术语、API 名和英文大小写"),
    ]
}

/// 后处理：中英混排自动空格（确定性规则，与 LLM 润色叠加）。
public enum TextPolish {
    public static func normalizeCJKSpacing(_ text: String) -> String {
        var t = text
        t = t.replacingOccurrences(of: "([\\u4e00-\\u9fff])([A-Za-z0-9])",
                                   with: "$1 $2", options: .regularExpression)
        t = t.replacingOccurrences(of: "([A-Za-z0-9])([\\u4e00-\\u9fff])",
                                   with: "$1 $2", options: .regularExpression)
        t = t.replacingOccurrences(of: "  +", with: " ", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespaces)
    }
}