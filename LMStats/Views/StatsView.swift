import SwiftUI

struct StatsView: View {
    @EnvironmentObject private var settings: AppSettings
    @StateObject private var viewModel = DashboardViewModel()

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
        .task { viewModel.startPolling() }
        .onDisappear { viewModel.stopPolling() }
    }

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
