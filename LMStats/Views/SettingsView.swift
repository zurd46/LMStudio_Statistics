import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var isTesting = false
    @State private var testResult: TestResult?
    @State private var showToken = false

    enum TestResult: Equatable {
        case success(String)
        case failure(String)

        var isSuccess: Bool { if case .success = self { return true } else { return false } }
        var message: String {
            switch self {
            case .success(let msg): return msg
            case .failure(let msg): return msg
            }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://impulsailocalllm.ngrok.dev", text: $settings.baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    HStack {
                        if showToken {
                            TextField("Bearer Token (optional)", text: $settings.bearerToken)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        } else {
                            SecureField("Bearer Token (optional)", text: $settings.bearerToken)
                        }
                        Button {
                            showToken.toggle()
                        } label: {
                            Image(systemName: showToken ? "eye.slash" : "eye")
                        }
                        .buttonStyle(.borderless)
                    }
                } header: {
                    Text("Verbindung")
                } footer: {
                    Text("Der Bearer Token wird sicher im iOS Keychain abgelegt. Bei LAN-Setups (http://…) erlaubt die App Klartext-HTTP via ATS-Freigabe.")
                }

                Section {
                    HStack {
                        Text("Refresh-Intervall")
                        Spacer()
                        Text("\(Int(settings.refreshInterval)) s")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Slider(value: $settings.refreshInterval, in: 1...30, step: 1)
                } header: {
                    Text("Realtime Polling")
                }

                Section {
                    Button {
                        Task { await testConnection() }
                    } label: {
                        HStack {
                            if isTesting { ProgressView().controlSize(.small) }
                            Text(isTesting ? "Teste…" : "Verbindung testen")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(isTesting || !settings.isConfigured)

                    if let result = testResult {
                        Label(result.message,
                              systemImage: result.isSuccess ? "checkmark.circle.fill" : "xmark.octagon.fill")
                            .foregroundStyle(result.isSuccess ? .green : .red)
                            .font(.footnote)
                    }
                } header: {
                    Text("Diagnose")
                }

                Section("Über") {
                    InfoRow(label: "App", value: "LMStats")
                    InfoRow(label: "Endpoint", value: "/v1/models (OpenAI)", mono: true)
                    InfoRow(label: "Version", value: Bundle.main.shortVersion)
                }
            }
            .navigationTitle("Einstellungen")
        }
    }

    // MARK: - Actions

    private func testConnection() async {
        guard let url = settings.normalizedBaseURL else {
            testResult = .failure("Ungültige URL")
            return
        }
        isTesting = true
        testResult = nil
        defer { isTesting = false }

        let service = LMStudioService()
        do {
            let models = try await service.fetchEnhancedModels(baseURL: url,
                                                               bearerToken: settings.bearerToken)
            let loaded = models.filter { $0.isLoaded }.count
            testResult = .success("OK — \(models.count) Modelle, \(loaded) geladen")
        } catch LMStudioError.unauthorized {
            testResult = .failure("Bearer Token abgelehnt (401).")
        } catch {
            testResult = .failure(error.localizedDescription)
        }
    }
}

private extension Bundle {
    var shortVersion: String {
        (object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.0"
    }
}

#Preview {
    SettingsView().environmentObject(AppSettings.shared)
}
