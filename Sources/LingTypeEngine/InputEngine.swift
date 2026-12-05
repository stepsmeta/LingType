import Foundation
import LingTypeCore

/// L0 传统输入引擎协议：拼音切分 + 词库 + n-gram，<1ms，永远兜底。
/// M1 接入 librime（BSD-3）；当前用内置演示词库占位。
/// 注意：词库不可使用 rime-ice（GPL-3.0），见 docs/research/01 §4.3。
public protocol InputEngine: AnyObject {
    /// 输入拼音串（如 "nihao"），返回候选。必须同步、毫秒级。
    func candidates(forPinyin pinyin: String) -> [Candidate]
    /// 提交候选，用于词频自学习
    func commit(_ candidate: Candidate, pinyin: String)
}

/// 演示引擎：最小词库 + 前缀匹配。仅用于 M0 打通 IMK 链路，M1 替换为 librime。
public final class DemoPinyinEngine: InputEngine {
    private var table: [String: [String]] = [
        "nihao": ["你好", "拟好"],
        "ni": ["你", "尼", "泥"],
        "hao": ["好", "号", "毫"],
        "zhongwen": ["中文", "重文"],
        "shuru": ["输入", "书塾"],
        "shurufa": ["输入法"],
        "lingxi": ["灵犀", "零息"],
        "women": ["我们"],
        "shi": ["是", "时", "事", "十"],
        "jie": ["界", "接", "节"],
        "shijie": ["世界"],
        "ceshi": ["测试", "侧视"],
    ]
    private var userFreq: [String: Int] = [:]

    public init() {}

    public func candidates(forPinyin pinyin: String) -> [Candidate] {
        let lowered = pinyin.lowercased()
        guard !lowered.isEmpty else { return [] }
        var texts = table[lowered] ?? []
        // 简拼/前缀：取所有以输入为前缀的键的首候选
        if texts.isEmpty {
            for (key, values) in table where key.hasPrefix(lowered) {
                if let first = values.first { texts.append(first) }
            }
        }
        return texts
            .sorted { (userFreq[$0] ?? 0, $0) > (userFreq[$1] ?? 0, $1) }
            .map { Candidate(text: $0) }
    }

    public func commit(_ candidate: Candidate, pinyin: String) {
        userFreq[candidate.text, default: 0] += 1
    }
}