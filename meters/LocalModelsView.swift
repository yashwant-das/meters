import SwiftUI

struct LocalModelsView: View {
    @ObservedObject var store: LocalModelsStore
    var configure: () -> Void
    @State private var expanded: Set<String> = []
    @State private var confirmation: ModelActionConfirmation?

    private var providers: [ModelProvider] { ModelProvider.allCases.filter { store.preferences.providers[$0]?.enabled == true } }
    private var models: [LoadedModel] { providers.flatMap { store.connections[$0]?.models ?? [] } }
    private var currentCount: Int { models.filter { store.isFresh($0.provider) }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Loaded models").fontWeight(.semibold)
                Spacer()
                Text(summary).foregroundStyle(.secondary).font(.system(size: 9))
            }
            .font(.system(size: 11))
            ForEach(providers) { provider in
                if let snapshot = store.connections[provider] {
                    if snapshot.status != .connected { connectionNotice(provider, snapshot: snapshot) }
                } else { connectionNotice(provider, snapshot: ModelConnectionSnapshot()) }
            }
            if !models.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(models.enumerated()), id: \.element.id) { index, model in
                        if index > 0 { Divider() }
                        modelRow(model)
                    }
                }
                .background(.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 9))
                .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(.primary.opacity(0.08)) }
                Text("Reported model memory overlaps system memory.")
                    .font(.system(size: 9)).foregroundStyle(.secondary)
            } else if providers.isEmpty || providers.allSatisfy({ store.connections[$0]?.status == .connected }) {
                VStack(spacing: 5) {
                    Image(systemName: "square.stack.3d.up").font(.system(size: 22)).foregroundStyle(.secondary)
                    Text(providers.isEmpty ? "No providers enabled" : "No models loaded")
                    Text(providers.isEmpty ? "Choose a provider in Customize." : "Start a model in Ollama or oMLX to see it here.")
                        .foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .font(.system(size: 10))
                .frame(maxWidth: .infinity).padding(.vertical, 16)
                .background(.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 8))
            }
            if let message = store.actionMessage {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "info.circle")
                    Text(message).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button { store.clearActionMessage() } label: { Image(systemName: "xmark") }
                        .buttonStyle(.plain).accessibilityLabel("Dismiss model action message")
                }
                .font(.system(size: 10)).foregroundStyle(.secondary)
                .padding(8).background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
            }
        }
        .alert(item: $confirmation) { command in
            Alert(title: Text(command.title), message: Text(command.message),
                  primaryButton: .destructive(Text(command.buttonTitle)) {
                      Task { await store.perform(command.action, modelID: command.model.id) }
                  }, secondaryButton: .cancel())
        }
    }

    private var summary: String {
        if providers.isEmpty { return "Off" }
        if models.isEmpty, providers.contains(where: { store.connections[$0] == nil || store.connections[$0]?.status == .connecting }) { return "Connecting…" }
        if models.isEmpty, providers.contains(where: { store.connections[$0]?.status != .connected }) { return "Unavailable" }
        let stale = models.count - currentCount
        return "\(currentCount) loaded" + (stale > 0 ? " · \(stale) last seen" : "")
    }

    private func connectionNotice(_ provider: ModelProvider, snapshot: ModelConnectionSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                if snapshot.status == .connecting { ProgressView().controlSize(.mini) }
                Text(snapshot.status == .connecting ? "Connecting to \(provider.title)…" :
                     (snapshot.status == .needsKey ? "Connect to \(provider.title)" : "\(provider.title) unavailable"))
                    .fontWeight(.medium)
            }
            if let message = snapshot.message { Text(message).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            if snapshot.updatedAt != nil, snapshot.status != .connected { Text("Showing last-known models.").foregroundStyle(.secondary) }
            if snapshot.status != .connecting {
                HStack(spacing: 10) {
                    Button("Connections…", action: configure)
                    Button("Retry") { store.refreshNow() }
                }
                .buttonStyle(.bordered).controlSize(.mini)
            }
        }
        .font(.system(size: 10))
        .frame(maxWidth: .infinity, alignment: .leading).padding(9)
        .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 7))
    }

    private func modelRow(_ model: LoadedModel) -> some View {
        let fresh = store.isFresh(model.provider)
        let isExpanded = expanded.contains(model.id)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Button {
                    if isExpanded { expanded.remove(model.id) } else { expanded.insert(model.id) }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 8)).foregroundStyle(.secondary).frame(width: 8)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(model.modelID.components(separatedBy: "/").last ?? model.modelID)
                                .font(.system(size: 11, weight: .semibold)).lineLimit(1).truncationMode(.middle)
                            HStack(spacing: 4) {
                                Text(model.provider.title).font(.system(size: 8))
                                    .padding(.horizontal, 3).padding(.vertical, 1)
                                    .overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(.primary.opacity(0.14)) }
                                Text(activity(model, fresh: fresh)).font(.system(size: 9)).lineLimit(1)
                                    .foregroundStyle(fresh && model.liveRate != nil ? Color("MetricTeal") : .secondary)
                            }
                            .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(model.modelID)
                .accessibilityLabel("\(model.modelID) details")
                .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
                VStack(alignment: .trailing, spacing: 4) {
                    Text(ModelFormatting.memory(model.memoryBytes, estimated: model.isEstimated)).font(.system(size: 11)).monospacedDigit()
                    Text(fresh ? "memory" : "last reported").font(.system(size: 8)).foregroundStyle(.secondary)
                }
                if store.controlsEnabled {
                    Button { confirmation = ModelActionConfirmation(model: model, action: .unload) } label: {
                        Image(systemName: "eject").font(.system(size: 12)).frame(width: 18, height: 22)
                    }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    .disabled(!store.canControl(model))
                    .help("Unload model").accessibilityLabel("Unload \(model.modelID)")
                }
            }
            .padding(10)
            if isExpanded { details(model, fresh: fresh).padding(.leading, 23).padding(.trailing, 10).padding(.bottom, 10) }
        }
    }

    private func activity(_ model: LoadedModel, fresh: Bool) -> String {
        if !fresh { return "Last seen" }
        if let operation = store.pending[model.id] {
            switch operation.action { case .unload: return "Unload requested…"; case .stop: return "Stop requested…" }
        }
        if let rate = ModelFormatting.rate(model.liveRate) { return "\(model.activity) · \(rate) tok/s" }
        return model.activity
    }

    private func details(_ model: LoadedModel, fresh: Bool) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Divider()
            if model.provider == .ollama {
                row("Loaded allocation", ModelFormatting.memory(model.memoryBytes))
                row("GPU allocation", ModelFormatting.memory(model.gpuBytes))
                row("Context capacity", model.contextLength.map { "\($0.formatted()) tokens" } ?? "N/A")
                if let expires = model.expiresAt {
                    row("Auto-unload", fresh ? (expires > Date() ? "In \(max(1, Int(ceil(expires.timeIntervalSinceNow / 60)))) min" : "Server managed") : "Unavailable")
                }
                row("Live generation speed", "Unavailable")
                Text("Loaded size reported by Ollama. This connection does not expose live request metrics.")
                    .font(.system(size: 9)).foregroundStyle(.secondary)
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Text("Generation speed").foregroundStyle(.secondary)
                    Spacer()
                    if fresh, let rate = ModelFormatting.rate(model.liveRate) {
                        Text(rate).font(.system(size: 19, weight: .semibold)).foregroundStyle(Color("MetricTeal"))
                        Text("tok/s").foregroundStyle(.secondary)
                    } else { Text(fresh ? "No live rate" : "Unavailable").foregroundStyle(.secondary) }
                }
                .font(.system(size: 10))
                row("Reported allocation", ModelFormatting.memory(model.memoryBytes, estimated: model.isEstimated))
                if let active = model.activeRequestCount { row("Active requests", fresh ? String(active) : "Unavailable") }
                if let waiting = model.waitingRequestCount { row("Queued requests", fresh ? String(waiting) : "Unavailable") }
                if fresh {
                    ForEach(model.requests) { request in requestRow(request, model: model) }
                }
                Text("Allocation reported by oMLX. Included in system memory. ≈ marks an estimate.")
                    .font(.system(size: 9)).foregroundStyle(.secondary)
            }
        }
    }

    private func requestRow(_ request: ModelRequest, model: LoadedModel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Request \(request.id.prefix(10))").lineLimit(1).truncationMode(.middle).help(request.id)
                Spacer(minLength: 4)
                Text(request.phase.rawValue.capitalized).foregroundStyle(Color("MetricTeal"))
            }
            .font(.system(size: 9))
            if let tokens = request.generatedTokens { row("Generated tokens", tokens.formatted()) }
            if let tokens = request.promptTokens { row("Input tokens", tokens.formatted()) }
            if store.controlsEnabled && model.canAbortRequests {
                HStack {
                    Spacer()
                    Button { confirmation = ModelActionConfirmation(model: model, action: .stop(requestID: request.id)) } label: {
                        Label("Stop request", systemImage: "stop.fill")
                    }
                    .font(.system(size: 9)).controlSize(.mini)
                    .disabled(!store.canControl(model))
                }
            }
        }
        .padding(7).background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 5))
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer(minLength: 6)
            Text(value).monospacedDigit().multilineTextAlignment(.trailing)
        }.font(.system(size: 10))
    }
}

private struct ModelActionConfirmation: Identifiable {
    let id = UUID()
    let model: LoadedModel
    let action: ModelControlAction
    var title: String { action == .unload ? "Unload \(model.modelID)?" : "Stop this request?" }
    var buttonTitle: String { action == .unload ? "Unload Model" : "Stop Request" }
    var message: String {
        if case .stop(let requestID) = action { return "End request \(requestID) on oMLX. The model stays loaded." }
        if model.provider == .ollama { return "Ask Ollama to unload this model. Active work may delay when memory is released. The downloaded model stays on disk." }
        return model.isBusy ? "This can interrupt active oMLX requests and unload the model. The downloaded model stays on disk." :
            "Unload this model from oMLX. The downloaded model stays on disk."
    }
}
