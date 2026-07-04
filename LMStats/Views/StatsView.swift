import SwiftUI

struct StatsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var viewModel: DashboardViewModel

    var body: some View {
        NavigationStack {
            List {
                Section("Server") {
                    InfoRow(label: "Status", value: viewModel.status.label)
                    InfoRow(label: "URL",
                            value: settings.normalizedBaseURL?.absoluteString ?? "—",
                            mono: true)
                    InfoRow(label: "Auth",
                            value: settings.bearerToken.isEmpty ? "Kein Token" : "Bearer gesetzt")
                    InfoRow(label: "Refresh-Intervall",
                            value: "\(Int(settings.refreshInterval)) s")
                    InfoRow(label: "Letzter Sync",
                            value: viewModel.lastUpdated.map { Self.timeFormatter.string(from: $0) } ?? "—")
                }

                Section("Geladene Modelle") {
                    if viewModel.loadedModels.isEmpty {
                        Text("Keine Modelle geladen.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(viewModel.loadedModels) { model in
                            NavigationLink(value: model) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(model.displayName).font(.subheadline.weight(.semibold))
                                    Text([model.arch, model.quantization, model.compatibilityType]
                                        .compactMap { $0 }.joined(separator: " • "))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                if let benchmark = viewModel.lastBenchmark, let model = viewModel.lastBenchmarkModel {
                    Section("Letzter Benchmark") {
                        InfoRow(label: "Modell", value: model, mono: true)
                        if let stats = benchmark.stats {
                            if let tps = stats.tokensPerSecond {
                                InfoRow(label: "Tokens / Sek.", value: String(format: "%.2f", tps))
                            }
                            if let ttft = stats.timeToFirstTokenSec {
                                InfoRow(label: "TTFT", value: String(format: "%.2f s", ttft))
                            }
                            if let gen = stats.generationTimeSec {
                                InfoRow(label: "Dauer", value: String(format: "%.2f s", gen))
                            }
                            if let reason = stats.stopReason {
                                InfoRow(label: "Stop Reason", value: reason)
                            }
                        }
                        if let usage = benchmark.usage {
                            InfoRow(label: "Tokens Prompt", value: "\(usage.promptTokens ?? 0)")
                            InfoRow(label: "Tokens Completion", value: "\(usage.completionTokens ?? 0)")
                            InfoRow(label: "Tokens Total", value: "\(usage.totalTokens ?? 0)")
                        }
                    }
                }

                Section {
                    let stats = viewModel.usageStats
                    InfoRow(label: "Tokens gesamt", value: formatCount(stats.totalTokens))
                    InfoRow(label: "Prompt Tokens", value: formatCount(stats.promptTokens))
                    InfoRow(label: "Completion Tokens", value: formatCount(stats.completionTokens))
                    InfoRow(label: "Anfragen", value: "\(stats.requestCount)")
                    InfoRow(label: "Beste Geschwindigkeit",
                            value: stats.bestTokensPerSecond > 0
                                ? String(format: "%.1f tok/s", stats.bestTokensPerSecond) : "—")
                    InfoRow(label: "Ø Geschwindigkeit",
                            value: stats.averageTokensPerSecond > 0
                                ? String(format: "%.1f tok/s", stats.averageTokensPerSecond) : "—")
                    if stats.hasData {
                        Button(role: .destructive) {
                            viewModel.resetUsageStats()
                        } label: {
                            Label("Token-Statistik zurücksetzen", systemImage: "arrow.counterclockwise")
                        }
                    }
                } header: {
                    Text("Token-Nutzung (kumuliert)")
                } footer: {
                    Text("Summiert über alle in der App ausgeführten Anfragen. LM Studio liefert keinen serverweiten Zähler.")
                }

                Section("Aggregat") {
                    InfoRow(label: "Modelle gesamt", value: "\(viewModel.models.count)")
                    InfoRow(label: "Geladen", value: "\(viewModel.loadedModels.count)")
                    InfoRow(label: "Verfügbar", value: "\(viewModel.availableModels.count)")
                    InfoRow(label: "Summe Kontext (loaded)",
                            value: "\(viewModel.totalContext) Tokens")
                }
            }
            .navigationTitle("Statistiken")
            .navigationDestination(for: LMStudioModel.self) { model in
                ModelDetailView(model: model, viewModel: viewModel)
            }
            .refreshable { await viewModel.refresh() }
        }
    }

    private func formatCount(_ count: Int) -> String {
        Self.numberFormatter.string(from: NSNumber(value: count)) ?? "\(count)"
    }

    private static let numberFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f
    }()

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .medium
        return f
    }()
}

#Preview {
    StatsView().environmentObject(AppSettings.shared)
}
