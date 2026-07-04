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
                    if let state = model.state {
                        InfoRow(label: "Status", value: state.capitalized)
                    }
                }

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
}
