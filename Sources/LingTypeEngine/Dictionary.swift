import Foundation

/// 词条。
public struct DictEntry {
    public let text: String
    public let syllables: [String]
    public let weight: Double
    public var pinyinKey: String { syllables.joined() }
    public var syllableKey: String { syllables.joined(separator: " ") }
}

/// rime-ice 词典加载与索引（GPL-3.0，与本项目许可兼容；保留上游署名）。
public final class PinyinDictionary {
    /// 按完整拼音（无空格）索引
    public private(set) var byPinyin: [String: [DictEntry]] = [:]
    /// 按音节序列（空格连接）索引，供整句 Viterbi 跨度匹配
    public private(set) var bySyllables: [String: [DictEntry]] = [:]
    /// 按声母简拼索引（如 "bj" → 北京），供简拼匹配
    public private(set) var byInitials: [String: [DictEntry]] = [:]
    public private(set) var count = 0

    static func initialKey(of syllable: String) -> String {
        if syllable.hasPrefix("zh") || syllable.hasPrefix("ch") || syllable.hasPrefix("sh") {
            return String(syllable.prefix(2))
        }
        return String(syllable.prefix(1))
    }

    public init() {}

    /// 从 bundle 资源加载所有 *.dict.yaml。
    public func loadBundled() {
        guard let urls = Bundle.module.urls(forResourcesWithExtension: "yaml", subdirectory: "Dictionary") else {
            NSLog("LingType: 未找到内置词典资源")
            return
        }
        for url in urls { load(file: url) }
        NSLog("LingType: 词典加载 \(count) 条")
    }

    public func load(file url: URL) {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else { return }
        var inData = false
        for rawLine in content.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(rawLine)
            if !inData {
                if line.trimmingCharacters(in: .whitespaces) == "..." { inData = true }
                continue
            }
            if line.isEmpty || line.hasPrefix("#") { continue }
            let parts = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard parts.count >= 2 else { continue }
            let text = String(parts[0])
            let pinyin = String(parts[1]).trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty, !pinyin.isEmpty else { continue }
            let syllables = pinyin.split(separator: " ").map(String.init)
            guard !syllables.isEmpty else { continue }
            let weight = parts.count >= 3 ? (Double(parts[2]) ?? 1) : 1
            let entry = DictEntry(text: text, syllables: syllables, weight: max(weight, 1))
            byPinyin[entry.pinyinKey, default: []].append(entry)
            bySyllables[entry.syllableKey, default: []].append(entry)
            let initialsKey = syllables.map { Self.initialKey(of: $0) }.joined()
            byInitials[initialsKey, default: []].append(entry)
            count += 1
        }
    }

    /// 每个拼音键按词频降序排序（加载后调用一次）。
    public func sortEntries() {
        for key in byPinyin.keys { byPinyin[key]?.sort { $0.weight > $1.weight } }
        for key in bySyllables.keys { bySyllables[key]?.sort { $0.weight > $1.weight } }
        for key in byInitials.keys { byInitials[key]?.sort { $0.weight > $1.weight } }
    }
}