#if DEBUG
import SwiftUI
import AppKit

/// Canvas preferences live in separate suites so previews never overwrite the app's choices.
private struct PreviewModelKeys: ModelCredentialStoring {
    func read(_ provider: ModelProvider) throws -> String? { nil }
    func save(_ value: String, for provider: ModelProvider) throws {}
    func remove(_ provider: ModelProvider) throws {}
}

private enum PreviewPreferences {
    static func store(_ name: String, layout: PopoverLayout = .grouped) -> UserDefaults {
        let store = UserDefaults(suiteName: "Meters.Canvas.\(name)")!
        store.set(layout.rawValue, forKey: Prefs.popoverLayoutKey)
        store.set(MenuBarStyle.text.rawValue, forKey: Prefs.menuBarStyleKey)
        return store
    }
}

private struct PreviewModelClient: LocalModelServing {
    var state = "connected"
    func fetch(_ provider: ModelProvider, address: String, key: String?) async throws -> [LoadedModel] {
        if state == "offline" { throw LocalModelError.connection }
        if state == "auth" && provider == .omlx { throw LocalModelError.unauthorized }
        if state == "empty" { return [] }
        if provider == .ollama {
            return [LoadedModel(provider: .ollama, modelID: "qwen3:8b", memoryBytes: 5_368_709_120,
                                gpuBytes: 5_368_709_120, contextLength: 32768)]
        }
        return [LoadedModel(provider: .omlx, modelID: "Qwen3-30B-A3B-4bit", memoryBytes: 18_790_481_920,
                            isEstimated: true, canAbortRequests: true, activeRequestCount: 1, waitingRequestCount: 0,
                            requests: [.init(id: "sample-request", phase: .generating, generatedTokens: 1264,
                                             promptTokens: 4096, tokensPerSecond: 42.5)])]
    }
    func perform(_ action: ModelControlAction, model: LoadedModel, address: String, key: String?) async throws {
        throw LocalModelError.unsupported
    }
}

private struct PopoverCanvas: View {
    let layout: PopoverLayout
    let scheme: ColorScheme
    let customizing: Bool
    let defaults: UserDefaults
    let showModels: Bool
    @StateObject private var monitor = SystemMonitor()
    @StateObject private var presentation = PopoverPresentation()
    @StateObject private var localModels: LocalModelsStore

    init(layout: PopoverLayout, scheme: ColorScheme, customizing: Bool = false, models: String? = nil) {
        self.layout = layout; self.scheme = scheme; self.customizing = customizing
        self.showModels = models != nil
        let defaults = PreviewPreferences.store("\(layout.rawValue)-\(scheme)-\(customizing)-\(models ?? "off")", layout: layout)
        defaults.set(models != nil, forKey: ModelPrefs.enabledKey)
        defaults.set(true, forKey: ModelPrefs.controlsKey)
        self.defaults = defaults
        _localModels = StateObject(wrappedValue: LocalModelsStore(defaults: defaults,
            client: PreviewModelClient(state: models ?? "empty"), credentials: PreviewModelKeys(), automaticallyPoll: false))
    }

    var body: some View {
        StatsView(monitor: monitor, presentation: presentation, localModels: localModels)
            .defaultAppStorage(defaults)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            .padding(20)
            .background(Color(nsColor: .windowBackgroundColor))
            .preferredColorScheme(scheme)
            .onAppear { presentation.customizing = customizing }
            .task { if showModels { await localModels.refresh() } }
    }
}

/// Render the actual AppKit status title, including the correctly sized symbol attachments.
private struct MenuBarCanvasTitle: NSViewRepresentable {
    let style: MenuBarStyle
    var models = false

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField(labelWithAttributedString: title)
        field.isSelectable = false
        field.lineBreakMode = .byClipping
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        field.attributedStringValue = title
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSTextField, context: Context) -> CGSize? {
        nsView.fittingSize
    }

    private var title: NSAttributedString {
        MenuBarRenderer.title(cpu: 10, ram: 39, gpu: 4, style: style, omlxSpeed: models ? "42.5" : nil,
                              omlxHistory: [18, 23, 21, 30, nil, 27, 34, 39, 35, 42.5])
    }
}

private struct MenuBarCanvas: View {
    let scheme: ColorScheme
    var models = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(MenuBarStyle.allCases) { style in
                VStack(alignment: .leading, spacing: 8) {
                    Text(style.title).font(.caption).foregroundStyle(.secondary)
                    MenuBarCanvasTitle(style: style, models: models)
                        .fixedSize()
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
                }
            }
        }
        .padding(24)
        .background(Color(nsColor: .windowBackgroundColor))
        .preferredColorScheme(scheme)
    }
}

#Preview("Grouped · Light", traits: .sizeThatFitsLayout) {
    PopoverCanvas(layout: .grouped, scheme: .light)
}

#Preview("Grouped · Dark", traits: .sizeThatFitsLayout) {
    PopoverCanvas(layout: .grouped, scheme: .dark)
}

#Preview("Compact · Light", traits: .sizeThatFitsLayout) {
    PopoverCanvas(layout: .compact, scheme: .light)
}

#Preview("Compact · Dark", traits: .sizeThatFitsLayout) {
    PopoverCanvas(layout: .compact, scheme: .dark)
}

#Preview("Activity Monitor · Light", traits: .sizeThatFitsLayout) {
    PopoverCanvas(layout: .activity, scheme: .light)
}

#Preview("Activity Monitor · Dark", traits: .sizeThatFitsLayout) {
    PopoverCanvas(layout: .activity, scheme: .dark)
}

#Preview("Menu bar · Light", traits: .sizeThatFitsLayout) {
    MenuBarCanvas(scheme: .light)
}

#Preview("Menu bar · Dark", traits: .sizeThatFitsLayout) {
    MenuBarCanvas(scheme: .dark)
}

#Preview("Customize · Light", traits: .sizeThatFitsLayout) {
    PopoverCanvas(layout: .compact, scheme: .light, customizing: true)
        .allowsHitTesting(false)
}

#Preview("Customize · Dark", traits: .sizeThatFitsLayout) {
    PopoverCanvas(layout: .compact, scheme: .dark, customizing: true)
        .allowsHitTesting(false)
}
#Preview("Local models · Light", traits: .sizeThatFitsLayout) {
    PopoverCanvas(layout: .compact, scheme: .light, models: "connected")
}
#Preview("Local models · Dark", traits: .sizeThatFitsLayout) {
    PopoverCanvas(layout: .compact, scheme: .dark, models: "connected")
}
#Preview("Local models · Offline", traits: .sizeThatFitsLayout) {
    PopoverCanvas(layout: .compact, scheme: .dark, models: "offline")
}
#Preview("Local models · API key needed", traits: .sizeThatFitsLayout) {
    PopoverCanvas(layout: .compact, scheme: .light, models: "auth")
}
#Preview("Local models · Empty", traits: .sizeThatFitsLayout) {
    PopoverCanvas(layout: .compact, scheme: .light, models: "empty")
}
#Preview("Model speed styles · Light", traits: .sizeThatFitsLayout) {
    MenuBarCanvas(scheme: .light, models: true)
}
#Preview("Model speed styles · Dark", traits: .sizeThatFitsLayout) {
    MenuBarCanvas(scheme: .dark, models: true)
}
#endif
