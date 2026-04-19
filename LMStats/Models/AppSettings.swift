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
        self.baseURL = defaults.string(forKey: Keys.baseURL) ?? "http://localhost:1234"
        let stored = defaults.double(forKey: Keys.refreshInterval)
        self.refreshInterval = stored > 0 ? stored : 3.0
        self.bearerToken = (try? KeychainHelper.read(service: Keys.keychainService,
                                                     account: Keys.keychainTokenAccount)) ?? ""
    }

    var normalizedBaseURL: URL? {
        var trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if !trimmed.lowercased().hasPrefix("http://") && !trimmed.lowercased().hasPrefix("https://") {
            trimmed = "http://" + trimmed
        }
        if trimmed.hasSuffix("/") { trimmed.removeLast() }
        return URL(string: trimmed)
    }

    var isConfigured: Bool {
        normalizedBaseURL != nil
    }
}
