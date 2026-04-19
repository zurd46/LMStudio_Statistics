# LMStats

Eine native **SwiftUI iOS App** (iPhone + iPad), die in Echtzeit Statistiken
eines [LM Studio](https://lmstudio.ai) Servers anzeigt: URL-Status, geladene
LLMs, technische Daten (Architektur, Quantisierung, Kontextgrösse, Runtime) und
Live-Benchmarks (Tokens/Sek., TTFT). Der Zugriff auf die LM Studio REST-API
wird per **Bearer Token** abgesichert; das Token wird im iOS Keychain
gespeichert.

## Features

- Dashboard mit Server-Status, aktivem Modell und Kern-Metriken als Kacheln.
- Modell-Übersicht mit Filter (Alle / Geladen / LLM / VLM / Embeddings) und
  Suche.
- Detail-Ansicht pro Modell: Publisher, Architektur, Quantisierung, Runtime
  (llama.cpp / MLX), max. & aktueller Kontext, State.
- Live-Benchmark: sendet einen kurzen Chat-Completion-Request und zeigt
  Tokens/Sek., Time-to-first-Token und Generationszeit aus `stats` der LM
  Studio Response.
- Statistiken-Tab mit Aggregat über alle Modelle und letztem Benchmark.
- Einstellungen: Server-URL, Bearer-Token (Keychain), Polling-Intervall,
  Verbindungstest.
- Polling-basiertes Realtime-Update (1–30 s, konfigurierbar).

## Projekt öffnen

1. Repo clonen.
2. `LMStats.xcodeproj` mit Xcode 15 oder neuer öffnen.
3. Signing Team wählen (Automatic Signing ist aktiv), dann einen iOS-Simulator
   oder ein Gerät (iOS 16+) auswählen und `⌘R`.

## LM Studio Server konfigurieren

In LM Studio den Developer-Tab öffnen und den lokalen Server starten. Falls
der Server mit API-Key-Schutz läuft, wird das Token als `Authorization: Bearer
<TOKEN>` erwartet.

In der App unter **Einstellungen**:

- **URL** z. B. `http://192.168.1.20:1234` (LAN) oder `http://localhost:1234`
  (Simulator).
- **Bearer Token** einfügen (optional, falls konfiguriert).
- **Refresh-Intervall** zwischen 1 und 30 s.

> Hinweis: Für LAN-Setups mit `http://` ist `NSAllowsArbitraryLoads` aktiviert.

## Architektur

```
LMStats/
├── LMStatsApp.swift            App-Entry
├── ContentView.swift           TabView
├── Models/
│   ├── LMStudioModels.swift    Codable structs für /api/v0/models, /v1/*
│   └── AppSettings.swift       ObservableObject + Keychain-Binding
├── Services/
│   ├── LMStudioService.swift   async/await REST-Client (actor)
│   └── KeychainHelper.swift    Security-Framework wrapper
├── ViewModels/
│   └── DashboardViewModel.swift @MainActor, Polling + Benchmark
└── Views/
    ├── DashboardView.swift
    ├── ModelsView.swift
    ├── ModelDetailView.swift
    ├── StatsView.swift
    ├── SettingsView.swift
    └── StatCard.swift          Wiederverwendbare UI-Bausteine
```

### Verwendete LM Studio Endpunkte

| Pfad                          | Zweck                                     |
|-------------------------------|-------------------------------------------|
| `GET /api/v0/models`          | Enhanced-Liste inkl. `state`, `arch`, `quantization`, Kontext |
| `GET /api/v0/models/{id}`     | Detail eines Modells                      |
| `POST /api/v0/chat/completions` | Benchmark mit `stats`-Antwort (TPS, TTFT) |

## Sicherheit

- Token liegt im **iOS Keychain** (`SecItem`, kSecClassGenericPassword).
- Nur HTTPS-URLs sollten im Produktiv-Einsatz verwendet werden; `http://` ist
  nur für LAN-Entwicklung freigegeben.

## Lizenz

MIT — siehe `LICENSE` (falls noch nicht vorhanden, kann diese Datei später
ergänzt werden).
