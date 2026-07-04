import SwiftUI

struct ModelDetailView: View {
    let model: LMStudioModel
    @ObservedObject var viewModel: DashboardViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                sectionCard(title: "Identität") {
                    InfoRow(label: "ID", value: model.id, mono: true)
                    if let publisher = model.publisher { InfoRow(label: "Publisher", value: publisher) }
                    if let type = model.type { InfoRow(label: "Typ", value: type.uppercased()) }
                    if let object = model.object { InfoRow(label: "Object", value: object) }
                }

                sectionCard(title: "Technische Daten") {
                    if let arch = model.arch { InfoRow(label: "Architektur", value: arch) }
                    if let quant = model.quantization { InfoRow(label: "Quantisierung", value: quant) }
                    if let compat = model.compatibilityType { InfoRow(label: "Runtime", value: compat) }
                    if let maxCtx = model.maxContextLength {
                        InfoRow(label: "Max Kontext", value: "\(maxCtx) Tokens")
                    }
                    if let loaded = model.loadedContextLength {
                        InfoRow(label: "Loaded Kontext", value: "\(loaded) Tokens")
                    }
                    if let size = model.sizeString {
                        InfoRow(label: "Dateigröße", value: size)
                    }
                    if let params = model.parametersString {
                        InfoRow(label: "Parameter", value: "\(params)")
                    }
                    if let state = model.state {
                        InfoRow(label: "Status", value: state.capitalized)
                    }
                }

                // MARK: Token-Nutzung für dieses Modell
                tokenUsageCard

                if model.isLoaded {
                    benchmarkCard
                }
            }
            .padding()
        }
        .navigationTitle(model.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Sections

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(model.isLoaded ? Color.green.opacity(0.15) : Color(.tertiarySystemBackground))
                    .frame(width: 56, height: 56)
                Image(systemName: model.kindIcon)
                    .font(.title2)
                    .foregroundStyle(model.isLoaded ? .green : .secondary)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(model.displayName)
                    .font(.headline)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    if model.isLoaded {
                        Text("LOADED")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(Color.green.opacity(0.2)))
                            .foregroundStyle(.green)
                    }
                    if let type = model.type {
                        Text(type.uppercased())
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Spacer()
        }
    }

    // MARK: - Token-Nutzung pro Modell

    @ViewBuilder
    private var tokenUsageCard: some View {
        let modelUsage = viewModel.modelUsageBreakdown.first(where: { $0.modelID == model.id })
        guard let usage = modelUsage else {
            sectionCard(title: "Token-Nutzung") {
                Text("Noch keine Token für dieses Modell erfasst.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            return
        }

        sectionCard(title: "Token-Nutzung") {
            InfoRow(label: "Tokens gesamt", value: formatCount(usage.totalTokens))
            InfoRow(label: "Prompt Tokens", value: formatCount(usage.promptTokens))
            InfoRow(label: "Completion Tokens", value: formatCount(usage.completionTokens))
            InfoRow(label: "Anfragen", value: "\(usage.requestCount)")

            if usage.bestTokensPerSecond > 0 {
                InfoRow(label: "Beste Geschwindigkeit",
                        value: String(format: "%.1f tok/s", usage.bestTokensPerSecond))
            }
            if usage.averageTokensPerSecond > 0 {
                InfoRow(label: "Ø Geschwindigkeit",
                        value: String(format: "%.1f tok/s", usage.averageTokensPerSecond))
            }
            if usage.totalGenerationTimeSec > 0 {
                InfoRow(label: "Gesamt-Generationszeit",
                        value: String(format: "%.1f s", usage.totalGenerationTimeSec))
            }
            if let first = usage.firstRequestDate {
                InfoRow(label: "Erste Anfrage", value: Self.dateFormatter.string(from: first))
            }
            if let last = usage.lastRequestDate {
                InfoRow(label: "Letzte Anfrage", value: Self.dateFormatter.string(from: last))
            }
        }
    }

    @ViewBuilder
    private var benchmarkCard: some View {
        sectionCard(title: "Live Benchmark") {
            if let stats = viewModel.lastBenchmark?.stats,
               viewModel.lastBenchmarkModel == model.id {
                if let tps = stats.tokensPerSecond {
                    InfoRow(label: "Tokens / Sek.", value: String(format: "%.2f", tps))
                }
                if let ttft = stats.timeToFirstTokenSec {
                    InfoRow(label: "Time-to-first-Token", value: String(format: "%.2f s", ttft))
                }
                if let gen = stats.generationTimeSec {
                    InfoRow(label: "Generationszeit", value: String(format: "%.2f s", gen))
                }
                if let reason = stats.stopReason {
                    InfoRow(label: "Stop Reason", value: reason)
                }
            } else if viewModel.lastBenchmarkModel == model.id,
                      let usage = viewModel.lastBenchmark?.usage {
                InfoRow(label: "Prompt Tokens", value: "\(usage.promptTokens ?? 0)")
                InfoRow(label: "Completion Tokens", value: "\(usage.completionTokens ?? 0)")
                InfoRow(label: "Total Tokens", value: "\(usage.totalTokens ?? 0)")
            } else if let error = viewModel.benchmarkError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
            } else {
                Text("Führe einen kleinen Test-Prompt aus, um Durchsatz & Latenz zu messen.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Button {
                Task { await viewModel.runBenchmark(on: model) }
            } label: {
                HStack {
                    if viewModel.isBenchmarking {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "bolt.fill")
                    }
                    Text(viewModel.isBenchmarking ? "Läuft…" : "Benchmark starten")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.accentColor)
                )
                .foregroundStyle(.white)
            }
            .disabled(viewModel.isBenchmarking)
            .padding(.top, 4)
        }
    }

    @ViewBuilder
    private func sectionCard<Content: View>(title: String,
                                            @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            VStack(spacing: 10) {
                content()
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }

    // MARK: - Helpers

    private func formatCount(_ count: Int) -> String {
        Self.numberFormatter.string(from: NSNumber(value: count)) ?? "\(count)"
    }

    private static let numberFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f
    }()

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }()
}

#Preview {
    ModelDetailView(model: LMStudioModel.preview, viewModel: DashboardViewModel())
}

// MARK: - Preview data

private extension LMStudioModel {
    static var preview: LMStudioModel {
        LMStudioModel(
            id: "local-models/mistral-7b-instruct-v0.2.Q4_K_M",
            object: "model",
            type: "llm",
            publisher: "Mistral AI",
            arch: "llama",
            compatibilityType: "llama.cpp",
            quantization: "Q4_K_M",
            state: "loaded",
            maxContextLength: 32768,
            loadedContextLength: 8192,
            size: 4_294_967_296,
            parameters: 7_000_000_000
        )
    }
}