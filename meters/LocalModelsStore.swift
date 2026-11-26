import Foundation
import Combine

nonisolated enum ModelPrefs {
    static let enabledKey = "localModels.enabled"
    static let controlsKey = "localModels.controls"
    static let menuSpeedKey = "localModels.menuSpeed"
    static func providerKey(_ provider: ModelProvider) -> String { "localModels.\(provider.rawValue).enabled" }
    static func addressKey(_ provider: ModelProvider) -> String { "localModels.\(provider.rawValue).address" }
}

nonisolated struct ModelConnectionPreferences: Equatable, Sendable {
    var enabled: Bool
    var address: String
}
nonisolated struct ModelPreferences: Equatable, Sendable {
    var enabled: Bool
    var controls: Bool
    var menuSpeed: Bool
    var providers: [ModelProvider: ModelConnectionPreferences]
    init(_ defaults: UserDefaults) {
        enabled = defaults.bool(forKey: ModelPrefs.enabledKey)
        controls = defaults.bool(forKey: ModelPrefs.controlsKey)
        menuSpeed = defaults.bool(forKey: ModelPrefs.menuSpeedKey)
        providers = Dictionary(uniqueKeysWithValues: ModelProvider.allCases.map { provider in
            (provider, ModelConnectionPreferences(
                enabled: defaults.object(forKey: ModelPrefs.providerKey(provider)) == nil || defaults.bool(forKey: ModelPrefs.providerKey(provider)),
                address: defaults.string(forKey: ModelPrefs.addressKey(provider)) ?? provider.defaultAddress))
        })
    }
}

nonisolated struct ModelConnectionSnapshot: Equatable, Sendable {
    enum Status: Sendable { case connecting, connected, offline, needsKey, error }
    var status: Status = .connecting
    var models: [LoadedModel] = []
    var updatedAt: Date?
    var message: String?
    func isFresh(at now: Date) -> Bool {
        guard status == .connected, let updatedAt else { return false }
        return (0...10).contains(now.timeIntervalSince(updatedAt))
    }
}

nonisolated struct PendingModelAction: Equatable, Sendable {
    let action: ModelControlAction
    let startedAt: Date
    var acceptedAfterPoll: Int?
}

@MainActor
final class LocalModelsStore: ObservableObject {
    @Published private(set) var preferences: ModelPreferences
    @Published private(set) var connections: [ModelProvider: ModelConnectionSnapshot] = [:]
    @Published private(set) var pending: [String: PendingModelAction] = [:]
    @Published private(set) var menuRateHistory: [Double?] = []
    @Published private(set) var actionMessage: String?
    var onUpdate: (() -> Void)?

    private let defaults: UserDefaults
    private let client: any LocalModelServing
    private let credentials: any ModelCredentialStoring
    private let automaticallyPoll: Bool
    private let now: () -> Date
    private var keys: [ModelProvider: String] = [:]
    private var keyFailures: Set<ModelProvider> = []
    private var visible = false
    private var generation = 0
    private var pollNumber = 0
    private var lastAppliedPoll: [ModelProvider: Int] = [:]
    private var pollTask: Task<Void, Never>?
    private var preferenceObserver: NSObjectProtocol?

    init(defaults: UserDefaults = .standard, client: any LocalModelServing = LocalModelClient(),
         credentials: any ModelCredentialStoring = KeychainModelCredentials(), automaticallyPoll: Bool = true,
         now: @escaping () -> Date = Date.init) {
        self.defaults = defaults; self.client = client; self.credentials = credentials
        self.automaticallyPoll = automaticallyPoll; self.now = now
        preferences = ModelPreferences(defaults)
        if preferences.enabled { reloadKeys() }
        preferenceObserver = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reloadPreferences() }
        }
        restartPolling()
    }

    deinit {
        pollTask?.cancel()
        if let preferenceObserver { NotificationCenter.default.removeObserver(preferenceObserver) }
    }

    var enabled: Bool { preferences.enabled }
    var controlsEnabled: Bool { preferences.controls }
    var menuSpeedEnabled: Bool { preferences.menuSpeed }
    var shouldPoll: Bool { enabled && (visible || menuSpeedEnabled) && preferences.providers.values.contains(where: \.enabled) }
    var menuRate: Double? {
        guard enabled, preferences.providers[.omlx]?.enabled == true,
              let snapshot = connections[.omlx], snapshot.isFresh(at: now()) else { return nil }
        let active = snapshot.models.filter { $0.requests.contains(where: { $0.phase == .generating }) }
        guard !active.isEmpty, active.allSatisfy({ $0.liveRate != nil }) else { return nil }
        let total = active.compactMap(\.liveRate).reduce(0, +)
        return total.isFinite ? total : nil
    }
    func isFresh(_ provider: ModelProvider) -> Bool { connections[provider]?.isFresh(at: now()) == true }
    func address(_ provider: ModelProvider) -> String { preferences.providers[provider]?.address ?? provider.defaultAddress }
    func hasSavedKey(_ provider: ModelProvider) -> Bool { keys[provider] != nil || keyFailures.contains(provider) }

    func setVisible(_ value: Bool) {
        guard visible != value else { return }
        visible = value
        restartPolling()
    }

    func reloadPreferences(reloadCredentials: Bool = false) {
        let next = ModelPreferences(defaults)
        guard next != preferences || reloadCredentials else { return }
        let connectionChanged = next.providers != preferences.providers || next.enabled != preferences.enabled || reloadCredentials
        preferences = next
        generation &+= 1
        pending = [:]
        actionMessage = nil
        if connectionChanged {
            menuRateHistory = []
            connections = [:]
            keys = [:]; keyFailures = []
            if enabled { reloadKeys() }
        }
        restartPolling()
        onUpdate?()
    }

    func saveConnection(_ provider: ModelProvider, address: String, newKey: String, removeKey: Bool) throws {
        let url = try ModelServerURL(address)
        let key = newKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.contains("\r"), !key.contains("\n") else { throw LocalModelError.credential }
        if removeKey { try credentials.remove(provider) }
        else if !key.isEmpty { try credentials.save(key, for: provider) }
        defaults.set(url.url.absoluteString, forKey: ModelPrefs.addressKey(provider))
        reloadPreferences(reloadCredentials: true)
    }

    func refreshNow() { restartPolling() }
    func clearActionMessage() { actionMessage = nil }

    func refresh() async {
        guard enabled else { return }
        let version = generation
        pollNumber &+= 1
        let number = pollNumber
        let configurations = preferences.providers
        let client = client, keys = keys, failedKeys = keyFailures
        await withTaskGroup(of: (ModelProvider, Result<[LoadedModel], LocalModelError>).self) { group in
            for provider in ModelProvider.allCases where configurations[provider]?.enabled == true {
                let address = configurations[provider]!.address
                group.addTask {
                    if failedKeys.contains(provider) { return (provider, .failure(.credential)) }
                    do { return (provider, .success(try await client.fetch(provider, address: address, key: keys[provider]))) }
                    catch let error as LocalModelError { return (provider, .failure(error)) }
                    catch { return (provider, .failure(.connection)) }
                }
            }
            for await (provider, result) in group {
                guard version == generation, !Task.isCancelled else { continue }
                apply(result, provider: provider, poll: number)
            }
        }
    }

    func canControl(_ model: LoadedModel) -> Bool {
        enabled && controlsEnabled && preferences.providers[model.provider]?.enabled == true && isFresh(model.provider)
            && !model.isLoading && pending[model.id] == nil
    }

    @discardableResult func perform(_ action: ModelControlAction, modelID: String) async -> Bool {
        guard let model = connections.values.flatMap(\.models).first(where: { $0.id == modelID }), canControl(model) else {
            actionMessage = "Controls are disabled or this model’s status is out of date. Refresh before trying again."
            return false
        }
        if case .stop(let id) = action {
            guard model.canAbortRequests, model.provider == .omlx, model.requests.contains(where: { $0.id == id }) else {
                actionMessage = LocalModelError.unsupported.localizedDescription
                return false
            }
        }
        let version = generation, address = address(model.provider), key = keys[model.provider]
        pending[modelID] = PendingModelAction(action: action, startedAt: now())
        actionMessage = nil
        do {
            try await client.perform(action, model: model, address: address, key: key)
            guard version == generation else { return false }
            pending[modelID]?.acceptedAfterPoll = pollNumber
            restartPolling()
            return true
        } catch {
            guard version == generation else { return false }
            pending[modelID] = nil
            actionMessage = (error as? LocalModelError ?? .connection).localizedDescription
            // Timeouts/errors do not prove that the server ignored an action.
            restartPolling()
            return false
        }
    }

    private func reloadKeys() {
        for provider in ModelProvider.allCases where preferences.providers[provider]?.enabled == true {
            do { keys[provider] = try credentials.read(provider) }
            catch { keyFailures.insert(provider) }
        }
    }

    private func apply(_ result: Result<[LoadedModel], LocalModelError>, provider: ModelProvider, poll: Int) {
        guard poll >= (lastAppliedPoll[provider] ?? 0) else { return }
        lastAppliedPoll[provider] = poll
        var snapshot = connections[provider] ?? ModelConnectionSnapshot()
        switch result {
        case .success(let models):
            snapshot.models = models; snapshot.updatedAt = now(); snapshot.status = .connected; snapshot.message = nil
            for (id, operation) in pending where id.hasPrefix(provider.rawValue + ":") {
                guard let accepted = operation.acceptedAfterPoll, poll > accepted else { continue }
                let model = models.first(where: { $0.id == id })
                let finished: Bool
                switch operation.action {
                case .unload: finished = model == nil
                case .stop(let requestID): finished = model == nil || !model!.requests.contains(where: { $0.id == requestID })
                }
                if finished { pending[id] = nil }
                else if now().timeIntervalSince(operation.startedAt) > 30 {
                    pending[id] = nil
                    actionMessage = "The action is not yet confirmed. The model may still be in use. Refresh before retrying."
                }
            }
        case .failure(let error):
            snapshot.status = error == .unauthorized ? .needsKey : (error == .connection || error == .timedOut ? .offline : .error)
            snapshot.message = error.localizedDescription
        }
        // A disconnected server cannot leave a control permanently stuck as pending.
        for (id, operation) in pending where id.hasPrefix(provider.rawValue + ":") {
            if operation.acceptedAfterPoll != nil && now().timeIntervalSince(operation.startedAt) > 30 {
                pending[id] = nil
                actionMessage = "The action is not yet confirmed. Refresh the connection before retrying."
            }
        }
        connections[provider] = snapshot
        if provider == .omlx {
            menuRateHistory.append(menuRate)
            if menuRateHistory.count > 30 { menuRateHistory.removeFirst(menuRateHistory.count - 30) }
        }
        onUpdate?()
    }

    private func restartPolling() {
        pollTask?.cancel(); pollTask = nil
        guard automaticallyPoll, shouldPoll else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let delay = await self?.pollAndDelay() else { return }
                do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            }
        }
    }
    private func pollAndDelay() async -> Double? {
        guard shouldPoll else { return nil }
        await refresh()
        return visible ? 2 : (menuRate == nil ? 15 : 5)
    }
}
