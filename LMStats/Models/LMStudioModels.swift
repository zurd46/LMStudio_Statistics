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
