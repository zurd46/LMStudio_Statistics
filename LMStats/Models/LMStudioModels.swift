import Foundation

// MARK: - LM Studio REST API (/api/v0) enhanced model info

struct LMStudioModelList: Decodable {
    let data: [LMStudioModel]
    let object: String?
}

struct LMStudioModel: Decodable, Identifiable, Hashable {
    let id: String
    let object: String?
    let type: String?
    let publisher: String?
    let arch: String?
    let compatibilityType: String?
    let quantization: String?
    let state: String?
    let maxContextLength: Int?
    let loadedContextLength: Int?

    enum CodingKeys: String, CodingKey {
        case id, object, type, publisher, arch, quantization, state
        case compatibilityType = "compatibility_type"
        case maxContextLength = "max_context_length"
        case loadedContextLength = "loaded_context_length"
    }

    var isLoaded: Bool {
        guard let state = state?.lowercased() else { return false }
        return state == "loaded" || state == "loading"
    }

    var displayName: String {
        id.split(separator: "/").last.map(String.init) ?? id
    }

    var kindIcon: String {
        switch type?.lowercased() {
        case "llm": return "brain.head.profile"
        case "vlm": return "eye.circle"
        case "embeddings": return "scope"
        default: return "cube"
        }
    }
}

// MARK: - OpenAI-compatible models (/v1/models) fallback

struct OpenAIModelList: Decodable {
    let data: [OpenAIModel]
}

struct OpenAIModel: Decodable {
    let id: String
    let object: String?
    let ownedBy: String?

    enum CodingKeys: String, CodingKey {
        case id, object
        case ownedBy = "owned_by"
    }
}

// MARK: - Chat completion (used for test ping / live token stats)

struct ChatCompletionRequest: Encodable {
    let model: String
    let messages: [ChatMessage]
    let temperature: Double?
    let maxTokens: Int?
    let stream: Bool

    enum CodingKeys: String, CodingKey {
        case model, messages, temperature, stream
        case maxTokens = "max_tokens"
    }
}

struct ChatMessage: Codable {
    let role: String
    let content: String
}

struct ChatCompletionResponse: Decodable {
    let id: String?
    let model: String?
    let choices: [Choice]
    let usage: Usage?
    let stats: Stats?

    struct Choice: Decodable {
        let index: Int?
        let message: ChatMessage?
        let finishReason: String?

        enum CodingKeys: String, CodingKey {
            case index, message
            case finishReason = "finish_reason"
        }
    }

    struct Usage: Decodable {
        let promptTokens: Int?
        let completionTokens: Int?
        let totalTokens: Int?

        enum CodingKeys: String, CodingKey {
            case promptTokens = "prompt_tokens"
            case completionTokens = "completion_tokens"
            case totalTokens = "total_tokens"
        }
    }

    struct Stats: Decodable {
        let tokensPerSecond: Double?
        let timeToFirstTokenSec: Double?
        let generationTimeSec: Double?
        let stopReason: String?

        enum CodingKeys: String, CodingKey {
            case tokensPerSecond = "tokens_per_second"
            case timeToFirstTokenSec = "time_to_first_token"
            case generationTimeSec = "generation_time"
            case stopReason = "stop_reason"
        }
    }
}

// MARK: - Cumulative token usage (aggregated across all app requests)

/// Aggregated token & throughput statistics accumulated from every chat
/// completion the app performs. LM Studio's REST API has no server-wide token
/// counter, so this is the app's own running total (persisted across launches).
struct TokenUsageStats: Codable, Equatable {
    var promptTokens: Int = 0
    var completionTokens: Int = 0
    var totalTokens: Int = 0
    var requestCount: Int = 0

    var lastTokensPerSecond: Double = 0
    var bestTokensPerSecond: Double = 0
    /// Summed generation time, used to derive an average throughput.
    var totalGenerationTimeSec: Double = 0

    var firstRequestDate: Date?
    var lastRequestDate: Date?

    static let empty = TokenUsageStats()

    /// Average tokens/sec weighted by generation time (completion tokens ÷ time).
    var averageTokensPerSecond: Double {
        guard totalGenerationTimeSec > 0 else { return 0 }
        return Double(completionTokens) / totalGenerationTimeSec
    }

    var averageTokensPerRequest: Double {
        guard requestCount > 0 else { return 0 }
        return Double(totalTokens) / Double(requestCount)
    }

    var hasData: Bool { requestCount > 0 }

    mutating func record(usage: ChatCompletionResponse.Usage?,
                         stats: ChatCompletionResponse.Stats?,
                         date: Date) {
        let prompt = usage?.promptTokens ?? 0
        let completion = usage?.completionTokens ?? 0
        promptTokens += prompt
        completionTokens += completion
        totalTokens += usage?.totalTokens ?? (prompt + completion)

        if let tps = stats?.tokensPerSecond, tps > 0 {
            lastTokensPerSecond = tps
            bestTokensPerSecond = max(bestTokensPerSecond, tps)
        }
        if let gen = stats?.generationTimeSec, gen > 0 {
            totalGenerationTimeSec += gen
        }

        requestCount += 1
        if firstRequestDate == nil { firstRequestDate = date }
        lastRequestDate = date
    }
}

// MARK: - Server status derived from reachability

enum ServerStatus: Equatable {
    case unknown
    case online
    case unauthorized
    case offline(String)

    var label: String {
        switch self {
        case .unknown: return "Unbekannt"
        case .online: return "Online"
        case .unauthorized: return "Nicht autorisiert"
        case .offline(let msg): return "Offline — \(msg)"
        }
    }

    var isOnline: Bool {
        if case .online = self { return true }
        return false
    }
}
