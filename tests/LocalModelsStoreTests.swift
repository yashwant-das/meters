import Foundation

final class ModelKeyFixture: ModelCredentialStoring {
    var values: [ModelProvider: String] = [:]
    var reads = 0
    func read(_ provider: ModelProvider) throws -> String? { reads += 1; return values[provider] }
    func save(_ value: String, for provider: ModelProvider) throws { values[provider] = value }
    func remove(_ provider: ModelProvider) throws { values[provider] = nil }
}

actor ModelServerFixture: LocalModelServing {
    var models: [LoadedModel] = []
    var failure: LocalModelError?
    var actions = 0
    var fetches = 0
    var suspend = false
    var held: CheckedContinuation<Void, Never>?
    func set(models: [LoadedModel]) { self.models = models }
    func set(failure: LocalModelError?) { self.failure = failure }
    func holdNext() { suspend = true }
    func isHeld() -> Bool { held != nil }
    func release() { held?.resume(); held = nil }
    func fetch(_ provider: ModelProvider, address: String, key: String?) async throws -> [LoadedModel] {
        fetches += 1
        let result = models.filter { $0.provider == provider }
        if suspend && provider == .ollama { suspend = false; await withCheckedContinuation { held = $0 } }
        if let failure { throw failure }
        return result
    }
    func perform(_ action: ModelControlAction, model: LoadedModel, address: String, key: String?) async throws {
        if let failure { throw failure }
        actions += 1
    }
}

@main struct LocalModelsStoreTests {
    @MainActor static func main() async throws {
        let suite = "Meters.ModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let client = ModelServerFixture(), keys = ModelKeyFixture()
        var now = Date(timeIntervalSince1970: 1000)
        let store = LocalModelsStore(defaults: defaults, client: client, credentials: keys, automaticallyPoll: false, now: { now })
        assert(!store.enabled && !store.controlsEnabled && !store.menuSpeedEnabled && !store.shouldPoll)
        await store.refresh()
        let disabledFetches = await client.fetches
        assert(disabledFetches == 0 && keys.reads == 0)
        defaults.set(true, forKey: ModelPrefs.enabledKey)
        store.reloadPreferences()
        assert(store.enabled && !store.shouldPoll)
        store.setVisible(true)
        assert(store.shouldPoll)
        let ollama = LoadedModel(provider: .ollama, modelID: "m", memoryBytes: 100)
        let omlx = LoadedModel(provider: .omlx, modelID: "m", memoryBytes: 200, canAbortRequests: true,
                               requests: [.init(id: "r1", phase: .generating, tokensPerSecond: 42)])
        await client.set(models: [ollama, omlx])
        await store.refresh()
        assert(store.connections[.ollama]?.models.count == 1 && store.menuRate == 42)
        assert(store.menuRateHistory.count == 1 && store.menuRateHistory.last! == 42)
        let denied = await store.perform(.unload, modelID: ollama.id)
        let deniedActions = await client.actions
        assert(!denied && deniedActions == 0)
        defaults.set(true, forKey: ModelPrefs.controlsKey); store.reloadPreferences()
        await store.refresh()
        let accepted = await store.perform(.unload, modelID: ollama.id)
        assert(accepted)
        assert(store.pending[ollama.id] != nil, "Accepted does not mean unloaded")
        await store.refresh()
        assert(store.pending[ollama.id] != nil && store.connections[.ollama]?.models.count == 1)
        await client.set(models: [omlx]); await store.refresh()
        assert(store.pending[ollama.id] == nil && store.connections[.ollama]?.models.isEmpty == true)
        let stopAccepted = await store.perform(.stop(requestID: "r1"), modelID: omlx.id)
        assert(stopAccepted && store.pending[omlx.id] != nil)
        await client.set(failure: .connection)
        now = now.addingTimeInterval(31)
        await store.refresh()
        assert(store.pending[omlx.id] == nil, "Unconfirmed action must expire even when the server disconnects")
        assert(store.actionMessage != nil)
        await client.set(failure: .unauthorized); await store.refresh()
        assert(store.connections[.omlx]?.status == .needsKey && store.menuRate == nil)
        assert(store.menuRateHistory.last! == nil, "Unavailable rates must create gaps in the history")
        assert(store.connections[.omlx]?.models.count == 1, "Error must retain clearly stale rows")
        let staleAction = await store.perform(.stop(requestID: "r1"), modelID: omlx.id)
        assert(!staleAction)
        await client.set(failure: nil); await store.refresh()
        now = now.addingTimeInterval(11)
        assert(store.menuRate == nil && !store.canControl(omlx))
        await client.set(models: [ollama]); await store.refresh()
        await client.holdNext()
        let earlier = Task { await store.refresh() }
        for _ in 0..<500 { if await client.isHeld() { break }; await Task.yield() }
        await client.set(models: [])
        await store.refresh()
        await client.release(); await earlier.value
        assert(store.connections[.ollama]?.models.isEmpty == true, "Older poll must not overwrite newer data")
        await client.set(models: [ollama])
        await client.holdNext()
        let old = Task { await store.refresh() }
        for _ in 0..<500 { if await client.isHeld() { break }; await Task.yield() }
        let wasHeld = await client.isHeld()
        assert(wasHeld)
        defaults.set("http://localhost:9999", forKey: ModelPrefs.addressKey(.ollama))
        store.reloadPreferences()
        await client.release(); await old.value
        assert(store.connections[.ollama]?.models.isEmpty != false, "Obsolete endpoint result must be discarded")
        assert(store.menuRateHistory.isEmpty, "Connection changes must clear previous rate history")
        try store.saveConnection(.omlx, address: "http://localhost:8000", newKey: "example-secret", removeKey: false)
        assert(keys.values[.omlx] == "example-secret")
        assert(!defaults.dictionaryRepresentation().values.contains { ($0 as? String) == "example-secret" })
        try store.saveConnection(.omlx, address: "http://localhost:8000", newKey: "", removeKey: false)
        assert(keys.values[.omlx] == "example-secret", "Blank key must preserve the saved credential")
        try store.saveConnection(.omlx, address: "http://localhost:8000", newKey: "", removeKey: true)
        assert(keys.values[.omlx] == nil)
        store.setVisible(false)
        assert(!store.shouldPoll)
        defaults.set(false, forKey: ModelPrefs.enabledKey); store.reloadPreferences()
        let count = await client.fetches
        await store.refresh()
        let finalCount = await client.fetches
        assert(finalCount == count)
        print("Local model store tests passed")
    }
}
