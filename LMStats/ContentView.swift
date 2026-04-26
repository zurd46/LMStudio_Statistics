import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var settings: AppSettings
    @StateObject private var viewModel = DashboardViewModel()

    var body: some View {
        TabView {
            DashboardView()
                .tabItem { Label("Dashboard", systemImage: "square.grid.2x2") }

            ModelsView()
                .tabItem { Label("Modelle", systemImage: "brain.head.profile") }

            StatsView()
                .tabItem { Label("Stats", systemImage: "chart.bar.xaxis") }

            SettingsView()
                .tabItem { Label("Einstellungen", systemImage: "gearshape") }
        }
        .environmentObject(viewModel)
        .task { viewModel.startPolling() }
        .onDisappear { viewModel.stopPolling() }
    }
}

#Preview {
    ContentView().environmentObject(AppSettings.shared)
}
