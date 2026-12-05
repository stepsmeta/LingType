import Foundation
import Combine
import VoiceKit

/// 听写模式与热词配置（UserDefaults 持久化）。
final class VoiceModeStore: ObservableObject {
    @Published var modes: [VoiceMode]
    @Published var hotwordsText: String

    private let modesKey = "voice.modes"
    private let hotwordsKey = "voice.hotwords"

    init() {
        if let data = UserDefaults.standard.data(forKey: modesKey),
           let saved = try? JSONDecoder().decode([VoiceMode].self, from: data), !saved.isEmpty {
            modes = saved
        } else {
            modes = VoiceMode.defaults
        }
        hotwordsText = UserDefaults.standard.string(forKey: hotwordsKey) ?? ""
    }

    func save() {
        if let data = try? JSONEncoder().encode(modes) {
            UserDefaults.standard.set(data, forKey: modesKey)
        }
        UserDefaults.standard.set(hotwordsText, forKey: hotwordsKey)
    }

    /// 按前台 App 解析模式：优先 App 绑定，否则默认模式。
    func resolve(bundleID: String?) -> VoiceMode {
        if let bundleID, let bound = modes.first(where: { $0.appBundleID == bundleID }) {
            return bound
        }
        return modes.first(where: { $0.id == "default" }) ?? modes.first ?? VoiceMode(id: "default", name: "智能润色", tone: "")
    }

    /// 热词：手动列表 + 输入法个人词频 top 词。
    var hotwords: [String] {
        var words = hotwordsText
            .split(whereSeparator: { $0 == "\n" || $0 == "," || $0 == "，" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        // 个人词库：输入法用户词频文件
        if let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first,
           let data = try? Data(contentsOf: support.appendingPathComponent("LingType/userfreq.json")),
           let freq = try? JSONDecoder().decode([String: Double].self, from: data) {
            words += freq.sorted { $0.value > $1.value }.prefix(50).map(\.key)
        }
        return Array(Set(words)).prefix(80).map { $0 }
    }
}