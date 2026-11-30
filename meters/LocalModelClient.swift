import Foundation

nonisolated struct ModelServerURL: Equatable, Sendable {
    let url: URL
    init(_ address: String) throws {
        guard let components = URLComponents(string: address.trimmingCharacters(in: .whitespacesAndNewlines)),
              ["http", "https"].contains(components.scheme?.lowercased() ?? ""),
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil,
              components.query == nil, components.fragment == nil,
              components.port == nil || (1...65535).contains(components.port!),
              let url = components.url else { throw LocalModelError.invalidAddress }
        self.url = url
    }
    func endpoint(_ segments: [String]) -> URL {
        var parts = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_~")
        let prefix = parts.percentEncodedPath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        parts.percentEncodedPath = "/" + ([prefix].filter { !$0.isEmpty } + segments.map {
            $0.addingPercentEncoding(withAllowedCharacters: safe)!
        }).joined(separator: "/")
        return parts.url!
    }
}

nonisolated enum ModelControlAction: Equatable, Sendable {
    case unload
    case stop(requestID: String)
}

nonisolated protocol ModelHTTPTransport: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

/// Credentials must never be forwarded to a redirect destination.
nonisolated final class ModelRedirectBlocker: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

nonisolated struct ModelSessionTransport: ModelHTTPTransport {
    private let session: URLSession
    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 4
        configuration.timeoutIntervalForResource = 8
        configuration.urlCache = nil
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        session = URLSession(configuration: configuration, delegate: ModelRedirectBlocker(), delegateQueue: nil)
    }
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw LocalModelError.invalidResponse }
        return (data, response)
    }
}

nonisolated protocol LocalModelServing: Sendable {
    func fetch(_ provider: ModelProvider, address: String, key: String?) async throws -> [LoadedModel]
    func perform(_ action: ModelControlAction, model: LoadedModel, address: String, key: String?) async throws
}

nonisolated struct LocalModelClient: LocalModelServing {
    let transport: any ModelHTTPTransport
    init(transport: any ModelHTTPTransport = ModelSessionTransport()) { self.transport = transport }

    func fetch(_ provider: ModelProvider, address: String, key: String?) async throws -> [LoadedModel] {
        let path = provider == .ollama ? ["api", "ps"] : ["admin", "api", "activity"]
        let request = try makeRequest(address: address, segments: path, key: key)
        return try LocalModelDecoder.decode(provider, data: await send(request))
    }

    func perform(_ action: ModelControlAction, model: LoadedModel, address: String, key: String?) async throws {
        let segments: [String]
        var body: [String: Any] = [:]
        switch action {
        case .unload:
            if model.provider == .ollama {
                segments = ["api", "generate"]
                body = ["model": model.modelID, "prompt": "", "keep_alive": 0, "stream": false]
            } else { segments = ["admin", "api", "models", model.modelID, "unload"] }
        case .stop(let requestID):
            guard model.provider == .omlx, model.canAbortRequests,
                  model.requests.contains(where: { $0.id == requestID }) else { throw LocalModelError.unsupported }
            segments = ["admin", "api", "models", model.modelID, "requests", requestID, "abort"]
        }
        var request = try makeRequest(address: address, segments: segments, key: key)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        _ = try await send(request)
    }

    private func makeRequest(address: String, segments: [String], key: String?) throws -> URLRequest {
        let server = try ModelServerURL(address)
        var request = URLRequest(url: server.endpoint(segments), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 4)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let key = key?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty {
            guard !key.contains("\r"), !key.contains("\n") else { throw LocalModelError.credential }
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func send(_ request: URLRequest) async throws -> Data {
        do {
            try Task.checkCancellation()
            let (data, response) = try await transport.data(for: request)
            try Task.checkCancellation()
            switch response.statusCode {
            case 200..<300: break
            case 401, 403: throw LocalModelError.unauthorized
            case 404: throw request.httpMethod == "GET" ? LocalModelError.monitoringUnavailable : LocalModelError.notFound
            case 405, 501: throw LocalModelError.unsupported
            case 409: throw LocalModelError.busy
            default: throw LocalModelError.server(response.statusCode)
            }
            guard data.count <= 2_097_152 else { throw LocalModelError.invalidResponse }
            return data
        } catch is CancellationError { throw CancellationError() }
        catch let error as LocalModelError { throw error }
        catch let error as URLError {
            if error.code == .cancelled { throw CancellationError() }
            throw error.code == .timedOut ? LocalModelError.timedOut : LocalModelError.connection
        } catch { throw LocalModelError.connection }
    }
}
