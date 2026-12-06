import Foundation
import Combine
import LingTypeAI
import LingTypeCore

/// 云端 Provider 配置管理（BYOK）。配置存 UserDefaults，Key 存 Keychain。
final class ProviderStore: ObservableObject {
    @Published var configs: [ProviderConfig]
    @Published var selectedID: String = ""

    private let defaultsKey = "lingtype.providers.configs"
    private let selectedKey = "lingtype.providers.selected"

    init() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let saved = try? JSONDecoder().decode([ProviderConfig].self, from: data), !saved.isEmpty {
            configs = saved
        } else {
            configs = ProviderPresets.all
        }
        // 本地模型始终可选
        if !configs.contains(where: { $0.id == "local" }) {
            configs.insert(ProviderPresets.local, at: 0)
        }
        selectedID = UserDefaults.standard.string(forKey: selectedKey) ?? configs.first?.id ?? ""
    }

    func save() {
        if let data = try? JSONEncoder().encode(configs) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
        UserDefaults.standard.set(selectedID, forKey: selectedKey)
    }

    var selectedConfig: ProviderConfig? {
        configs.first { $0.id == selectedID }
    }

    func activeProvider() -> ChatProvider? {
        guard let cfg = selectedConfig else { return nil }
        let key = Keychain.get(cfg.apiKeyAccount) ?? ""
        return OpenAICompatibleProvider(config: cfg, apiKey: key)
    }

    func setKey(_ key: String, for id: String) {
        guard let cfg = configs.first(where: { $0.id == id }) else { return }
        if key.isEmpty { Keychain.delete(cfg.apiKeyAccount) }
        else { Keychain.set(key, account: cfg.apiKeyAccount) }
    }

    func key(for id: String) -> String {
        guard let cfg = configs.first(where: { $0.id == id }) else { return "" }
        return Keychain.get(cfg.apiKeyAccount) ?? ""
    }

    func update(_ config: ProviderConfig) {
        if let i = configs.firstIndex(where: { $0.id == config.id }) {
            configs[i] = config
        } else {
            configs.append(config)
        }
        save()
    }

    func addCustom(name: String, baseURL: String, model: String) {
        let id = "custom-\(UUID().uuidString.prefix(8))"
        let cfg = ProviderConfig(id: id, name: name, baseURL: baseURL,
                                 defaultModel: model, apiKeyAccount: "lingtype.\(id)")
        configs.append(cfg)
        selectedID = id
        save()
    }
}