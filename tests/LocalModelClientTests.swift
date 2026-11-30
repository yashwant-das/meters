import Foundation

actor ModelTransportFixture: ModelHTTPTransport {
    var requests: [URLRequest] = []
    var status = 200
    var payload = Data(#"{"models":[]}"#.utf8)
    func set(status: Int) { self.status = status }
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        return (payload, HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }
}

@main struct LocalModelClientTests {
    static func main() async throws {
        let transport = ModelTransportFixture()
        let client = LocalModelClient(transport: transport)
        _ = try await client.fetch(.ollama, address: "http://127.0.0.1:11434/proxy", key: "sample-key")
        let first = await transport.requests[0]
        assert(first.url!.path == "/proxy/api/ps")
        assert(first.value(forHTTPHeaderField: "Authorization") == "Bearer sample-key")
        for address in ["file:///tmp/x", "http://u:p@localhost:8000", "https://example.com/?key=secret", "http://localhost/#x", "http://localhost:0"] {
            do { _ = try ModelServerURL(address); assertionFailure("Invalid server URL accepted") }
            catch { assert(error as? LocalModelError == .invalidAddress) }
        }
        let model = LoadedModel(provider: .omlx, modelID: "org/model name:8b", canAbortRequests: true,
                                requests: [.init(id: "r/1", phase: .generating)])
        try await client.perform(.stop(requestID: "r/1"), model: model, address: "http://127.0.0.1:8000", key: nil)
        let stop = await transport.requests.last!
        assert(stop.httpMethod == "POST")
        assert(stop.url!.absoluteString.contains("org%2Fmodel%20name%3A8b"))
        assert(stop.url!.absoluteString.contains("r%2F1/abort"))
        let ollama = LoadedModel(provider: .ollama, modelID: "gemma3:12b")
        try await client.perform(.unload, model: ollama, address: "http://localhost:11434", key: nil)
        let unload = await transport.requests.last!
        let body = try JSONSerialization.jsonObject(with: unload.httpBody!) as! [String: Any]
        assert(unload.httpMethod == "POST" && unload.url!.path == "/api/generate")
        assert(body["model"] as? String == "gemma3:12b" && body["keep_alive"] as? Int == 0)
        assert(body["stream"] as? Bool == false)
        do {
            try await client.perform(.stop(requestID: "x"), model: ollama, address: "http://localhost:11434", key: nil)
            assertionFailure("Unsupported request stop allowed")
        } catch { assert(error as? LocalModelError == .unsupported) }
        await transport.set(status: 401)
        do {
            _ = try await client.fetch(.ollama, address: "http://localhost:11434", key: nil)
            assertionFailure("Unauthorized response accepted")
        } catch { assert(error as? LocalModelError == .unauthorized) }
        await transport.set(status: 404)
        do {
            _ = try await client.fetch(.omlx, address: "http://localhost:8000", key: nil)
            assertionFailure("Missing monitoring endpoint accepted")
        } catch { assert(error as? LocalModelError == .monitoringUnavailable) }
        do {
            try await client.perform(.unload, model: model, address: "http://localhost:8000", key: nil)
            assertionFailure("Missing model accepted")
        } catch { assert(error as? LocalModelError == .notFound) }
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            do {
                _ = try await client.fetch(.ollama, address: "http://localhost:11434", key: nil)
                assertionFailure("Cancelled fetch accepted")
            } catch { assert(error is CancellationError) }
        }
        await cancelled.value
        print("Local model HTTP tests passed")
    }
}
