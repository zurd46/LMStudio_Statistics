import SwiftUI

struct ModelsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var viewModel: DashboardViewModel
    @State private var searchText: String = ""
    @State private var filter: Filter = .all

    enum Filter: String, CaseIterable, Identifiable {
        case all = "Alle"
        case loaded = "Geladen"
        case llm = "LLM"
        case vlm = "VLM"
        case embeddings = "Embeddings"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Filter", selection: $filter) {
                        ForEach(Filter.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                ForEach(groupedSections, id: \.title) { section in
                    Section(section.title) {
                        ForEach(section.models) { model in
                            NavigationLink(value: model) {
                                modelRow(model)
                            }
                        }
                    }
                }

                if filteredModels.isEmpty && !viewModel.isLoading {
                    Section {
                        Text("Keine Modelle gefunden.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Modelle")
            .searchable(text: $searchText, prompt: "Modell suchen")
            .refreshable { await viewModel.refresh() }
            .overlay {
                if viewModel.models.isEmpty && viewModel.isLoading {
                    ProgressView()
                }
            }
            .navigationDestination(for: LMStudioModel.self) { model in
                ModelDetailView(model: model, viewModel: viewModel)
            }
        }
    }

    // MARK: - Rows

    private func modelRow(_ model: LMStudioModel) -> some View {
        HStack(spacing: 12) {
            Image(systemName: model.kindIcon)
                .foregroundStyle(model.isLoaded ? .green : .secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.displayName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                HStack(spacing: 8) {
                    if let type = model.type { Text(type.uppercased()) }
                    if let arch = model.arch { Text(arch) }
                    if let quant = model.quantization { Text(quant) }
                    if let size = model.sizeString { Text(size) }
                    if let params = model.parametersString { Text("\(params) params") }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            Spacer()
            if model.isLoaded {
                Text("LOADED")
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Capsule().fill(Color.green.opacity(0.2)))
                    .foregroundStyle(.green)
            }
        }
    }

    // MARK: - Filtering

    private var filteredModels: [LMStudioModel] {
        viewModel.models.filter { model in
            let matchesSearch = searchText.isEmpty ||
                model.id.localizedCaseInsensitiveContains(searchText) ||
                (model.arch?.localizedCaseInsensitiveContains(searchText) ?? false) ||
                (model.publisher?.localizedCaseInsensitiveContains(searchText) ?? false)
            guard matchesSearch else { return false }
            switch filter {
            case .all: return true
            case .loaded: return model.isLoaded
            case .llm: return model.type?.lowercased() == "llm"
            case .vlm: return model.type?.lowercased() == "vlm"
            case .embeddings: return model.type?.lowercased() == "embeddings"
            }
        }
    }

    private struct GroupedSection {
        let title: String
        let models: [LMStudioModel]
    }

    private var groupedSections: [GroupedSection] {
        let loaded = filteredModels.filter { $0.isLoaded }
        let available = filteredModels.filter { !$0.isLoaded }
        var sections: [GroupedSection] = []
        if !loaded.isEmpty { sections.append(.init(title: "Geladen (\(loaded.count))", models: loaded)) }
        if !available.isEmpty { sections.append(.init(title: "Verfügbar (\(available.count))", models: available)) }
        return sections
    }
}

#Preview {
    ModelsView().environmentObject(AppSettings.shared)
}