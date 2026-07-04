import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var viewModel: DashboardViewModel

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header

                    if let message = viewModel.errorMessage, !viewModel.status.isOnline {
                        errorBanner(message)
                    }

                    LazyVGrid(columns: columns, spacing: 12) {
                        StatCard(title: "Geladene Modelle",
                                 value: "\(viewModel.loadedModels.count)",
                                 subtitle: "von \(viewModel.models.count) verfügbar",
                                 systemImage: "brain",
                                 tint: .green)
                        StatCard(title: "Kontext aktiv",
                                 value: formatTokens(viewModel.totalContext),
                                 subtitle: "Summe loaded context",
                                 systemImage: "text.alignleft",
                                 tint: .blue)
                        StatCard(title: "Refresh",
                                 value: "\(Int(settings.refreshInterval))s",
                                 subtitle: "Polling-Intervall",
                                 systemImage: "arrow.clockwise",
                                 tint: .purple)
                        StatCard(title: "Letzte Aktualisierung",
                                 value: viewModel.lastUpdated.map { Self.timeFormatter.string(from: $0) } ?? "—",
                                 subtitle: viewModel.isLoading ? "lädt…" : "live",
                                 systemImage: "clock",
                                 tint: .orange)
                    }

                    if let primary = viewModel.primaryLoadedModel {
                        primaryModelCard(primary)
                    }

                    tokenUsageSection

                    loadedModelsSection
                }
                .padding()
            }
            .navigationTitle("LMStats")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await viewModel.refresh() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(viewModel.isLoading)
                }
            }
            .refreshable { await viewModel.refresh() }
        }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("LM Studio Server")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(settings.normalizedBaseURL?.absoluteString ?? "Nicht konfiguriert")
                        .font(.footnote.monospaced())
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                StatusBadge(status: viewModel.status)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.footnote)
            Spacer()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.orange.opacity(0.12))
        )
    }

    private func primaryModelCard(_ model: LMStudioModel) -> some View {
        NavigationLink(value: model) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: model.kindIcon)
                        .foregroundStyle(.green)
                    Text("Aktives Modell")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                Text(model.displayName)
                    .font(.title3.weight(.semibold))
                    .lineLimit(2)

                HStack(spacing: 12) {
                    Label(model.arch ?? "—", systemImage: "cpu")
                    if let quant = model.quantization {
                        Label(quant, systemImage: "square.stack.3d.down.right")
                    }
                    if let ctx = model.loadedContextLength {
                        Label(formatTokens(ctx), systemImage: "text.alignleft")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.green.opacity(0.12))
            )
        }
        .buttonStyle(.plain)
        .navigationDestination(for: LMStudioModel.self) { model in
            ModelDetailView(model: model, viewModel: viewModel)
        }
    }

    private var tokenUsageSection: some View {
        let stats = viewModel.usageStats
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Token-Nutzung")
                    .font(.headline)
                Spacer()
                if stats.hasData {
                    Button(role: .destructive) {
                        viewModel.resetUsageStats()
                    } label: {
                        Label("Zurücksetzen", systemImage: "arrow.counterclockwise")
                            .font(.caption)
                    }
                }
            }

            LazyVGrid(columns: columns, spacing: 12) {
                StatCard(title: "Tokens gesamt",
                         value: formatCount(stats.totalTokens),
                         subtitle: "über \(stats.requestCount) Anfragen",
                         systemImage: "number.circle",
                         tint: .pink)
                StatCard(title: "Prompt Tokens",
                         value: formatCount(stats.promptTokens),
                         subtitle: "Eingabe",
                         systemImage: "arrow.up.circle",
                         tint: .blue)
                StatCard(title: "Completion Tokens",
                         value: formatCount(stats.completionTokens),
                         subtitle: "Ausgabe",
                         systemImage: "arrow.down.circle",
                         tint: .green)
                StatCard(title: "Anfragen",
                         value: "\(stats.requestCount)",
                         subtitle: "Chat/Benchmark",
                         systemImage: "bolt.horizontal.circle",
                         tint: .orange)
            }

            VStack(spacing: 10) {
                InfoRow(label: "Letzte Geschwindigkeit", value: formatTPS(stats.lastTokensPerSecond))
                InfoRow(label: "Beste Geschwindigkeit", value: formatTPS(stats.bestTokensPerSecond))
                InfoRow(label: "Ø Geschwindigkeit", value: formatTPS(stats.averageTokensPerSecond))
                InfoRow(label: "Ø Tokens / Anfrage",
                        value: stats.hasData ? formatCount(Int(stats.averageTokensPerRequest.rounded())) : "—")
                if let first = stats.firstRequestDate {
                    InfoRow(label: "Erfasst seit", value: Self.dateFormatter.string(from: first))
                }
                if let last = stats.lastRequestDate {
                    InfoRow(label: "Letzte Anfrage", value: Self.dateFormatter.string(from: last))
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
            )

            if !stats.hasData {
                Text("Noch keine Tokens erfasst. Starte einen Benchmark, um Verbrauch & Durchsatz zu messen.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if let primary = viewModel.primaryLoadedModel {
                Button {
                    Task { await viewModel.runBenchmark(on: primary) }
                } label: {
                    HStack {
                        if viewModel.isBenchmarking {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "bolt.fill")
                        }
                        Text(viewModel.isBenchmarking
                             ? "Benchmark läuft…"
                             : "Benchmark: \(primary.displayName)")
                            .fontWeight(.semibold)
                            .lineLimit(1)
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

                if let error = viewModel.benchmarkError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private var loadedModelsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Geladene Modelle")
                .font(.headline)

            if viewModel.loadedModels.isEmpty {
                Text("Keine Modelle aktuell geladen. Lade ein Modell im LM Studio Tab „Developer“.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(.secondarySystemBackground))
                    )
            } else {
                VStack(spacing: 8) {
                    ForEach(viewModel.loadedModels) { model in
                        NavigationLink(value: model) {
                            loadedRow(model)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func loadedRow(_ model: LMStudioModel) -> some View {
        HStack(spacing: 12) {
            Image(systemName: model.kindIcon)
                .foregroundStyle(.green)
                .font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.displayName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                HStack(spacing: 8) {
                    if let type = model.type { Text(type.uppercased()) }
                    if let arch = model.arch { Text(arch) }
                    if let quant = model.quantization { Text(quant) }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            Spacer()
            if let ctx = model.loadedContextLength {
                Text(formatTokens(ctx))
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }

    // MARK: - Helpers

    private func formatTokens(_ count: Int) -> String {
        guard count > 0 else { return "—" }
        if count >= 1000 {
            let k = Double(count) / 1000.0
            return String(format: "%.1fk", k)
        }
        return "\(count)"
    }

    /// Full grouped count (e.g. "1,234,567") for exact token totals.
    private func formatCount(_ count: Int) -> String {
        Self.numberFormatter.string(from: NSNumber(value: count)) ?? "\(count)"
    }

    private func formatTPS(_ value: Double) -> String {
        value > 0 ? String(format: "%.1f tok/s", value) : "—"
    }

    private static let numberFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f
    }()

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .none
        f.timeStyle = .medium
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
    DashboardView()
        .environmentObject(AppSettings.shared)
}
