import Foundation

public enum ClipboardKind: String, Codable, CaseIterable, Sendable {
    case text, rich, image, file
    public var label: String {
        switch self {
        case .text: return "文本"
        case .rich: return "富文本"
        case .image: return "图片"
        case .file: return "文件"
        }
    }
}

/// 一次剪贴板抓取（监听器 → 存储）。
public struct ClipboardCapture: Sendable {
    public var kind: ClipboardKind
    public var text: String
    public var imageData: Data?
    public var filePaths: [String]
    public var sourceApp: String?

    public init(kind: ClipboardKind, text: String = "", imageData: Data? = nil,
                filePaths: [String] = [], sourceApp: String? = nil) {
        self.kind = kind
        self.text = text
        self.imageData = imageData
        self.filePaths = filePaths
        self.sourceApp = sourceApp
    }
}

/// 持久化条目。
public struct ClipboardEntry: Identifiable, Codable, Equatable {
    public var id: UUID
    public var kind: ClipboardKind
    public var text: String
    public var imageFileName: String?
    public var filePaths: [String]
    public var date: Date
    public var sourceApp: String?
    public var pinned: Bool

    public init(id: UUID = UUID(), kind: ClipboardKind, text: String,
                imageFileName: String? = nil, filePaths: [String] = [],
                date: Date = Date(), sourceApp: String? = nil, pinned: Bool = false) {
        self.id = id
        self.kind = kind
        self.text = text
        self.imageFileName = imageFileName
        self.filePaths = filePaths
        self.date = date
        self.sourceApp = sourceApp
        self.pinned = pinned
    }

    /// 用于去重与搜索的签名。
    public var signature: String {
        switch kind {
        case .text, .rich: return "\(kind.rawValue)|\(text)"
        case .image: return "image|\(imageFileName ?? "")"
        case .file: return "file|\(filePaths.joined(separator: "|"))"
        }
    }

    public var displayText: String {
        switch kind {
        case .text, .rich: return text
        case .image: return "[图片]"
        case .file: return filePaths.map { ($0 as NSString).lastPathComponent }.joined(separator: ", ")
        }
    }
}