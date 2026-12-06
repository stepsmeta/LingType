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

/// 后处理：确定性规则（与 LLM 润色叠加；模型不可用时仍保证基本规则）。
public enum TextPolish {
    /// 删除口述口语词 / 填充词（嗯、呃、啊、那个、就是说、然后就是、emmm 等）。
    public static func stripFillers(_ text: String) -> String {
        var t = text
        // 英文填充词（独立成词，忽略大小写）
        t = t.replacingOccurrences(of: #"(?i)\b(emm+|um+|uh+|erm+|hmm+)\b"#,
                                   with: "", options: .regularExpression)
        // 中文填充词 / 口头禅（作独立片段删除，避免误伤正常词）
        let fillers = ["然后就是", "就是说", "那个", "嗯", "呃", "啊", "哦", "唉", "嘛", "呢吧"]
        for f in fillers {
            t = t.replacingOccurrences(of: f, with: "")
        }
        // 清理残留标点 / 空白
        t = t.replacingOccurrences(of: #"[，,、]{2,}"#, with: "，", options: .regularExpression)
        t = t.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
        t = t.replacingOccurrences(of: #"^[，,、\s]+"#, with: "", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespaces)
    }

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