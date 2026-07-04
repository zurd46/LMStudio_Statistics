import Foundation

enum LMStudioError: LocalizedError {
    case invalidURL
    case unauthorized
    case http(Int, String)
    case decoding(Error)
    case transport(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Ungültige Server-URL."
        case .unauthorized: return "Bearer Token abgelehnt (401)."
        case .http(let code, let body):
            return "HTTP \(code): \(body.prefix(160))"
        case .decoding(let err): return "Decode-Fehler: \(err.localizedDescription)"
        case .transport(let err): return err.localizedDescription
        }
    }
}

actor LMStudioService {
    private let session: URLSession

    init(session: URLSession? = nil) {
        if let session = session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 10
            config.timeoutIntervalForResource = 20
            config.waitsForConnectivity = false
            self.session = URLSession(configuration: config)
        }
    }

    // MARK: - Public endpoints

    func fetchEnhancedModels(baseURL: URL, bearerToken: String) async throws -> [LMStudioModel] {
        do {
            let request = try makeRequest(baseURL: baseURL, path: "/api/v0/models", token: bearerToken)
            let list: LMStudioModelList = try await perform(request)
            return list.data
        } catch LMStudioError.http(404, _) {
            let request = try makeRequest(baseURL: baseURL, path: "/v1/models", token: bearerToken)
            let list: LMStudioModelList = try await perform(request)
            return list.data
        }
    }

    func fetchEnhancedModel(baseURL: URL, bearerToken: String, modelID: String) async throws -> LMStudioModel {
        let escaped = modelID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? modelID
        do {
            let request = try makeRequest(baseURL: baseURL, path: "/api/v0/models/\(escaped)", token: bearerToken)
            let model: LMStudioModel = try await perform(request)
            return model
        } catch LMStudioError.http(404, _) {
            let request = try makeRequest(baseURL: baseURL, path: "/v1/models/\(escaped)", token: bearerToken)
            let model: LMStudioModel = try await perform(request)
            return model
        }
    }

    func fetchOpenAIModels(baseURL: URL, bearerToken: String) async throws -> [OpenAIModel] {
        let request = try makeRequest(baseURL: baseURL, path: "/v1/models", token: bearerToken)
        let list: OpenAIModelList = try await perform(request)
        return list.data
    }

    /// Sends a tiny non-streaming chat completion so we can read back timing/throughput stats.
    func benchmarkModel(baseURL: URL,
                        bearerToken: String,
                        modelID: String,
                        prompt: String = "Say hi in one short sentence.",
                        maxTokens: Int = 24) async throws -> ChatCompletionResponse {
        var request = try makeRequest(baseURL: baseURL, path: "/v1/chat/completions", token: bearerToken)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = ChatCompletionRequest(
            model: modelID,
            messages: [ChatMessage(role: "user", content: prompt)],
            temperature: 0.2,
            maxTokens: maxTokens,
            stream: false
        )
        request.httpBody = try JSONEncoder().encode(body)

        let response: ChatCompletionResponse = try await perform(request)
        return response
    }

    // MARK: - Helpers

    private func makeRequest(baseURL: URL, path: String, token: String) throws -> URLRequest {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw LMStudioError.invalidURL
        }
        components.path = (components.path + path).replacingOccurrences(of: "//", with: "/")
        guard let url = components.url else { throw LMStudioError.invalidURL }

        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            request.setValue("Bearer \(trimmed)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func perform<T: Decodable>(_ request: URLRequest) async throws -> T {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw LMStudioError.transport(error)
        }

        guard let http = response as? HTTPURLResponse else {
            throw LMStudioError.http(-1, "Keine HTTP-Antwort")
        }
        if http.statusCode == 401 || http.statusCode == 403 {
            throw LMStudioError.unauthorized
        }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw LMStudioError.http(http.statusCode, body)
        }

        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw LMStudioError.decoding(error)
        }
    }
}
