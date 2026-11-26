import Foundation

nonisolated enum ModelProvider: String, CaseIterable, Identifiable, Sendable {
    case ollama, omlx
    var id: String { rawValue }
    var title: String { self == .ollama ? "Ollama" : "oMLX" }
    var defaultAddress: String { self == .ollama ? "http://127.0.0.1:11434" : "http://127.0.0.1:8000" }
}

nonisolated struct ModelRequest: Identifiable, Equatable, Sendable {
    enum Phase: String, Sendable { case waiting, prefilling, generating }
    let id: String
    let phase: Phase
    var generatedTokens: Int?
    var promptTokens: Int?
    var tokensPerSecond: Double?
}

nonisolated struct LoadedModel: Identifiable, Equatable, Sendable {
    let provider: ModelProvider
    let modelID: String
    var id: String { "\(provider.rawValue):\(modelID)" }
    var memoryBytes: Double?
    var isEstimated = false
    var gpuBytes: Double?
    var contextLength: Int?
    var expiresAt: Date?
    var ttlRemainingSeconds: Double?
    var isLoading = false
    var canAbortRequests = false
    var activeRequestCount: Int?
    var waitingRequestCount: Int?
    var requests: [ModelRequest] = []

    var liveRate: Double? {
        let generating = requests.filter { $0.phase == .generating }
        guard !generating.isEmpty, generating.allSatisfy({ $0.tokensPerSecond != nil }) else { return nil }
        let total = generating.compactMap(\.tokensPerSecond).reduce(0, +)
        return total.isFinite && total >= 0 ? total : nil
    }
    var isBusy: Bool { isLoading || (activeRequestCount ?? 0) > 0 || (waitingRequestCount ?? 0) > 0 || !requests.isEmpty }
    var activity: String {
        if isLoading { return "Loading" }
        if provider == .ollama { return "Loaded" }
        if requests.contains(where: { $0.phase == .generating }) { return "Generating" }
        if requests.contains(where: { $0.phase == .prefilling }) { return "Prefilling" }
        if (waitingRequestCount ?? 0) > 0 || requests.contains(where: { $0.phase == .waiting }) { return "Waiting" }
        return (activeRequestCount ?? 0) > 0 ? "Active" : "Loaded"
    }
}

nonisolated enum LocalModelError: Error, LocalizedError, Equatable {
    case invalidAddress, invalidResponse, monitoringUnavailable, unauthorized, unsupported, busy, notFound, connection, timedOut, server(Int), credential
    var errorDescription: String? {
        switch self {
        case .invalidAddress: return "Enter an HTTP or HTTPS server address without credentials, a query, or a fragment."
        case .invalidResponse: return "The server returned an unsupported model response. Check its version and address."
        case .monitoringUnavailable: return "Model monitoring is unavailable at this address. Check the server version and base address."
        case .unauthorized: return "The server requires a valid API key. Check the connection settings."
        case .unsupported: return "This server or engine does not support this action."
        case .busy: return "The model is busy or still loading. Wait and try again."
        case .notFound: return "The model or request is no longer available. Refresh and try again."
        case .connection: return "Couldn’t reach the server. Check that it is running and the address is correct."
        case .timedOut: return "The server did not respond in time. Refresh before retrying an action."
        case .server(let status): return "The server could not complete the request (HTTP \(status))."
        case .credential: return "Couldn’t access the saved API key. Update it in connection settings."
        }
    }
}

nonisolated enum ModelFormatting {
    static func memory(_ bytes: Double?, estimated: Bool = false) -> String {
        guard let bytes, bytes.isFinite, bytes >= 0 else { return "N/A" }
        return (estimated ? "≈" : "") + String(format: "%.1f GB", bytes / 1_073_741_824)
    }
    static func rate(_ rate: Double?) -> String? {
        guard let rate, rate.isFinite, rate >= 0 else { return nil }
        if rate >= 1_000_000 { return "1M+" }
        return rate >= 1000 ? String(format: "%.1fk", rate / 1000) : String(format: "%.1f", rate)
    }
}

nonisolated enum LocalModelDecoder {
    static func decode(_ provider: ModelProvider, data: Data) throws -> [LoadedModel] {
        do {
            let decoder = JSONDecoder()
            let models: [LoadedModel]
            switch provider {
            case .ollama:
                models = try decoder.decode(OllamaResponse.self, from: data).models.map { item in
                    guard let id = item.model ?? item.name, !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        throw LocalModelError.invalidResponse
                    }
                    return LoadedModel(provider: .ollama, modelID: id, memoryBytes: positive(item.size),
                                       gpuBytes: nonnegative(item.size_vram), contextLength: positiveInt(item.context_length),
                                       expiresAt: item.expires_at.flatMap(date))
                }
            case .omlx:
                models = try decoder.decode(OMLXResponse.self, from: data).active_models.models.map { item in
                    guard !item.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw LocalModelError.invalidResponse }
                    let actual = positive(item.actual_size)
                    var requests: [ModelRequest] = []
                    for (phase, rows) in [(ModelRequest.Phase.waiting, item.waiting), (.prefilling, item.prefilling), (.generating, item.generating)] {
                        for row in rows ?? [] where !row.request_id.isEmpty {
                            if !requests.contains(where: { $0.id == row.request_id }) {
                                requests.append(ModelRequest(id: row.request_id, phase: phase,
                                    generatedTokens: nonnegativeInt(row.generated_tokens), promptTokens: nonnegativeInt(row.prompt_tokens),
                                    tokensPerSecond: nonnegative(row.tokens_per_second)))
                            }
                        }
                    }
                    return LoadedModel(provider: .omlx, modelID: item.id, memoryBytes: actual ?? positive(item.estimated_size),
                                       isEstimated: actual == nil && positive(item.estimated_size) != nil,
                                       ttlRemainingSeconds: nonnegative(item.ttl_remaining_seconds),
                                       isLoading: item.is_loading ?? false, canAbortRequests: item.request_abort ?? false,
                                       activeRequestCount: nonnegativeInt(item.active_requests), waitingRequestCount: nonnegativeInt(item.waiting_requests),
                                       requests: requests)
                }
            }
            var seen = Set<String>()
            return models.filter { seen.insert($0.id).inserted }.sorted { $0.modelID.localizedStandardCompare($1.modelID) == .orderedAscending }
        } catch { throw LocalModelError.invalidResponse }
    }

    private static func nonnegative(_ value: Double?) -> Double? {
        value.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
    }
    private static func positive(_ value: Double?) -> Double? { nonnegative(value).flatMap { $0 > 0 ? $0 : nil } }
    private static func nonnegativeInt(_ value: Int?) -> Int? { value.flatMap { $0 >= 0 ? $0 : nil } }
    private static func positiveInt(_ value: Int?) -> Int? { value.flatMap { $0 > 0 ? $0 : nil } }
    private static func date(_ string: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: string) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: string)
    }

    private struct OllamaResponse: Decodable { let models: [OllamaModel] }
    private struct OllamaModel: Decodable {
        let model: String?
        let name: String?
        let size: Double?
        let size_vram: Double?
        let context_length: Int?
        let expires_at: String?
    }
    private struct OMLXResponse: Decodable { let active_models: OMLXActivity }
    private struct OMLXActivity: Decodable { let models: [OMLXModel] }
    private struct OMLXModel: Decodable {
        let id: String
        let actual_size: Double?
        let estimated_size: Double?
        let ttl_remaining_seconds: Double?
        let is_loading: Bool?
        let request_abort: Bool?
        let active_requests: Int?
        let waiting_requests: Int?
        let waiting: [OMLXRequest]?
        let prefilling: [OMLXRequest]?
        let generating: [OMLXRequest]?
    }
    private struct OMLXRequest: Decodable {
        let request_id: String
        let generated_tokens: Int?
        let prompt_tokens: Int?
        let tokens_per_second: Double?
    }
}
