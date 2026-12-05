import Foundation
import LingTypeCore

/// 生产级拼音引擎：rime-ice 词库 + 音节切分 + 词格 Viterbi 整句转换 + 用户词频自学习。
public final class PinyinEngine: InputEngine {
    private let dict = PinyinDictionary()
    private var userFreq: [String: Double] = [:]
    private let userFreqURL: URL

    public init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = support.appendingPathComponent("LingType", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        userFreqURL = dir.appendingPathComponent("userfreq.json")
        dict.loadBundled()
        dict.sortEntries()
        loadUserFreq()
    }

    private func score(_ e: DictEntry) -> Double {
        log(e.weight + 1) + (userFreq[e.text] ?? 0)
    }

    public func candidates(forPinyin pinyin: String) -> [Candidate] {
        let key = pinyin.lowercased()
        guard !key.isEmpty else { return [] }
        var result: [String] = []
        var seen = Set<String>()
        func push(_ t: String) {
            if !t.isEmpty && !seen.contains(t) { seen.insert(t); result.append(t) }
        }

        // 1. 整句 Viterbi（最佳路径）
        if let sylls = PinyinSyllables.segment(key), !sylls.isEmpty,
           let sentence = bestSentence(sylls) {
            push(sentence)
        }
        // 2. 精确拼音匹配词（词频 + 用户词频排序）
        if let entries = dict.byPinyin[key] {
            for e in entries.sorted(by: { score($0) > score($1) }).prefix(8) { push(e.text) }
        }
        // 3. 前缀补全（输入尚不完整）
        if result.count < 6 {
            for (k, entries) in dict.byPinyin where k.hasPrefix(key) && k != key {
                if let e = entries.max(by: { score($0) < score($1) }) { push(e.text) }
                if result.count >= 9 { break }
            }
        }
        return result.prefix(9).map { Candidate(text: $0) }
    }

    public func commit(_ candidate: Candidate, pinyin: String) {
        userFreq[candidate.text, default: 0] += 1
        saveUserFreq()
    }

    // MARK: - Viterbi

    private func lookup(_ span: [String]) -> [DictEntry] {
        var arr = dict.bySyllables[span.joined(separator: " ")] ?? []
        // 简拼：仅当所有 token 都是声母时按声母索引匹配
        if span.allSatisfy({ PinyinSyllables.initials.contains($0) }),
           let more = dict.byInitials[span.joined()] {
            arr += more
        }
        var seen = Set<String>()
        var out: [DictEntry] = []
        for e in arr where !seen.contains(e.text) { seen.insert(e.text); out.append(e) }
        return out
    }

    private func bestSentence(_ S: [String]) -> String? {
        let n = S.count
        guard n > 0 else { return nil }
        var best = [Double](repeating: -1e18, count: n + 1)
        var backWord = [String?](repeating: nil, count: n + 1)
        var backStart = [Int](repeating: 0, count: n + 1)
        best[0] = 0
        for j in 1...n {
            for i in 0..<j {
                guard best[i] > -1e17 else { continue }
                let span = Array(S[i..<j])
                for e in lookup(span) {
                    let s = best[i] + score(e)
                    if s > best[j] {
                        best[j] = s
                        backWord[j] = e.text
                        backStart[j] = i
                    }
                }
            }
        }
        guard best[n] > -1e17 else { return nil }
        var words: [String] = []
        var k = n
        while k > 0 {
            guard let w = backWord[k] else { return nil }
            words.append(w)
            k = backStart[k]
        }
        return words.reversed().joined()
    }

    // MARK: - 自学习持久化

    private func loadUserFreq() {
        guard let data = try? Data(contentsOf: userFreqURL),
              let saved = try? JSONDecoder().decode([String: Double].self, from: data) else { return }
        userFreq = saved
    }

    private func saveUserFreq() {
        guard let data = try? JSONEncoder().encode(userFreq) else { return }
        try? data.write(to: userFreqURL)
    }
}