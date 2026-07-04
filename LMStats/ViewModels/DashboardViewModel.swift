import Foundation
import Combine

@MainActor
final class DashboardViewModel: ObservableObject {
    @Published private(set) var status: ServerStatus = .unknown
    @Published private(set) var models: [LMStudioModel] = []
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var errorMessage: String?
    @Published private(set) var isLoading: Bool = false

    @Published private(set) var lastBenchmark: ChatCompletionResponse?
    @Published private(set) var lastBenchmarkModel: String?
    @Published private(set) var isBenchmarking: Bool = false
    @Published private(set) var benchmarkError: String?

    /// Running total of tokens & throughput across all app requests (persisted).
    @Published private(set) var usageStats: TokenUsageStats = .empty

    private let settings: AppSettings
    private let service: LMStudioService
    private var pollTask: Task<Void, Never>?

    private static let usageStatsKey = "lmstats.usageStats"

    init(settings: AppSettings = .shared, service: LMStudioService = LMStudioService()) {
        self.settings = settings
        self.service = service
        loadUsageStats()
    }

    // MARK: - Derived

    var loadedModels: [LMStudioModel] { models.filter { $0.isLoaded } }
    var availableModels: [LMStudioModel] { models.filter { !$0.isLoaded } }
    var totalContext: Int { loadedModels.compactMap(\.loadedContextLength).reduce(0, +) }
    var primaryLoadedModel: LMStudioModel? { loadedModels.first }

    // MARK: - Polling

    func startPolling() {
        stopPolling()
        pollTask = Task { [weak self] in
            guard let self else { return }
            await self.refresh()
            while !Task.isCancelled {
                let interval = self.settings.refreshInterval
                try? await Task.sleep(nanoseconds: UInt64(max(1.0, interval) * 1_000_000_000))
                if Task.isCancelled { break }
                await self.refresh()
            }
        }
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    // MARK: - Actions

    func refresh() async {
        guard let url = settings.normalizedBaseURL else {
            status = .offline("Server-URL nicht gesetzt")
            errorMessage = "Bitte konfiguriere die LM Studio URL in den Einstellungen."
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let list = try await service.fetchEnhancedModels(baseURL: url,
                                                             bearerToken: settings.bearerToken)
            self.models = list.sorted { lhs, rhs in
                if lhs.isLoaded != rhs.isLoaded { return lhs.isLoaded && !rhs.isLoaded }
                return lhs.id.localizedCaseInsensitiveCompare(rhs.id) == .orderedAscending
            }
            self.status = .online
            self.errorMessage = nil
            self.lastUpdated = Date()
        } catch LMStudioError.unauthorized {
            self.status = .unauthorized
            self.errorMessage = "Bearer Token ist ungültig oder fehlt."
        } catch let error as LMStudioError {
            self.status = .offline(error.localizedDescription)
            self.errorMessage = error.localizedDescription
        } catch {
            self.status = .offline(error.localizedDescription)
            self.errorMessage = error.localizedDescription
        }
    }

    func runBenchmark(on model: LMStudioModel) async {
        guard let url = settings.normalizedBaseURL else { return }
        isBenchmarking = true
        benchmarkError = nil
        lastBenchmarkModel = model.id
        defer { isBenchmarking = false }

        do {
            let result = try await service.benchmarkModel(baseURL: url,
                                                          bearerToken: settings.bearerToken,
                                                          modelID: model.id)
            self.lastBenchmark = result
            recordUsage(from: result)
        } catch let error as LMStudioError {
            self.benchmarkError = error.localizedDescription
        } catch {
            self.benchmarkError = error.localizedDescription
        }
    }

    // MARK: - Token usage tracking

    private func recordUsage(from response: ChatCompletionResponse) {
        usageStats.record(usage: response.usage, stats: response.stats, date: Date())
        persistUsageStats()
    }

    func resetUsageStats() {
        usageStats = .empty
        UserDefaults.standard.removeObject(forKey: Self.usageStatsKey)
    }

    private func loadUsageStats() {
        guard let data = UserDefaults.standard.data(forKey: Self.usageStatsKey),
              let stats = try? JSONDecoder().decode(TokenUsageStats.self, from: data) else { return }
        usageStats = stats
    }

    private func persistUsageStats() {
        guard let data = try? JSONEncoder().encode(usageStats) else { return }
        UserDefaults.standard.set(data, forKey: Self.usageStatsKey)
    }
}
