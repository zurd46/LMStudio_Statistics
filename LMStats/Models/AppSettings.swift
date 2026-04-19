import Foundation
import Combine

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private enum Keys {
        static let baseURL = "lmstats.baseURL"
        static let refreshInterval = "lmstats.refreshInterval"
        static let keychainService = "app.lmstats.LMStats"
        static let keychainTokenAccount = "bearerToken"
    }

    @Published var baseURL: String {
        didSet { UserDefaults.standard.set(baseURL, forKey: Keys.baseURL) }
    }

    @Published var refreshInterval: Double {
        didSet { UserDefaults.standard.set(refreshInterval, forKey: Keys.refreshInterval) }
    }

    @Published var bearerToken: String {
        didSet {
            if bearerToken.isEmpty {
                try? KeychainHelper.delete(service: Keys.keychainService,
                                           account: Keys.keychainTokenAccount)
            } else {
                try? KeychainHelper.save(bearerToken,
                                         service: Keys.keychainService,
                                         account: Keys.keychainTokenAccount)
            }
        }
    }

    private init() {
        let defaults = UserDefaults.standard
        self.baseURL = defaults.string(forKey: Keys.baseURL) ?? "https://impulsailocalllm.ngrok.dev"
        let stored = defaults.double(forKey: Keys.refreshInterval)
        self.refreshInterval = stored > 0 ? stored : 3.0
        let keychainToken = (try? KeychainHelper.read(service: Keys.keychainService,
                                                      account: Keys.keychainTokenAccount)) ?? ""
        if keychainToken.isEmpty {
            let fallback = "sk-lm-AdKehLuj:HHmJ5lABgwMq10hrRgBJ"
            try? KeychainHelper.save(fallback,
                                     service: Keys.keychainService,
                                     account: Keys.keychainTokenAccount)
            self.bearerToken = fallback
        } else {
            self.bearerToken = keychainToken
        }
    }

    var normalizedBaseURL: URL? {
        var trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if !trimmed.lowercased().hasPrefix("http://") && !trimmed.lowercased().hasPrefix("https://") {
            trimmed = "http://" + trimmed
        }
        if trimmed.hasSuffix("/") { trimmed.removeLast() }
        if trimmed.lowercased().hasSuffix("/v1") {
            trimmed.removeLast(3)
        }
        return URL(string: trimmed)
    }

    var isConfigured: Bool {
        normalizedBaseURL != nil
    }
}
