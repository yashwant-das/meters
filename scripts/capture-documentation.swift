// Documentation-only fixtures. Compile with the production views, not MetersApp.swift.
// These values illustrate the UI; they are not performance measurements.
import SwiftUI
import AppKit
import Combine

@MainActor
final class SystemMonitor: ObservableObject {
    let cpu = 24.0
    let ram = 56.25
    var gpu: Double? = 18
    var efficiencyCPU: Double? = 32
    var performanceCPU: Double? = 16
    let memory: MemoryBreakdown? = .init(internalPages: 28, purgeablePages: 0, wiredPages: 4,
                                       compressedPages: 4, pageSize: 1_073_741_824, totalBytes: 64 * 1_073_741_824)
    var gpuMemoryGB: Double? = 10
    let loadAverage = [2.4, 1.9, 1.8]
    let uptime: TimeInterval = 10_000
    let thermalState = ProcessInfo.ThermalState.nominal
    let ramTotalGB = 64.0
    var ramUsedGB: Double { (memory?.usedBytes ?? 0) / 1_073_741_824 }
    let historySeconds = 118
    let historyTimes = (0..<60).map { Double($0 * 2) }
    let cpuHistory: [Double?] = (0..<60).map { 18 + 8 * sin(Double($0) / 4) }
    let efficiencyHistory: [Double?] = (0..<60).map { 22 + 13 * sin(Double($0) / 4) }
    let performanceHistory: [Double?] = (0..<60).map { 18 + 13 * sin(Double($0) / 4 + 0.8) }
    var gpuHistory: [Double?] = (0..<60).map { 12 + 9 * sin(Double($0) / 5) }
    var gpuMemoryHistory: [Double?] = (0..<60).map { 14 + 5 * sin(Double($0) / 6) }
}

private struct DocumentationModelKeys: ModelCredentialStoring {
    func read(_ provider: ModelProvider) throws -> String? { nil }
    func save(_ value: String, for provider: ModelProvider) throws {}
    func remove(_ provider: ModelProvider) throws {}
}

private struct DocumentationModelClient: LocalModelServing {
    var state: String
    func fetch(_ provider: ModelProvider, address: String, key: String?) async throws -> [LoadedModel] {
        if state == "offline" { throw LocalModelError.connection }
        if state == "auth" && provider == .omlx { throw LocalModelError.unauthorized }
        if state == "empty" { return [] }
        if provider == .ollama { return [LoadedModel(provider: .ollama, modelID: "qwen3:8b", memoryBytes: 5_368_709_120, gpuBytes: 5_368_709_120, contextLength: 32768)] }
        return [LoadedModel(provider: .omlx, modelID: "Qwen3-30B-A3B-4bit", memoryBytes: 18_790_481_920,
                            isEstimated: true, canAbortRequests: true, activeRequestCount: 1, waitingRequestCount: 0,
                            requests: [.init(id: "sample-request", phase: .generating, generatedTokens: 1264, promptTokens: 4096, tokensPerSecond: 42.5)])]
    }
    func perform(_ action: ModelControlAction, model: LoadedModel, address: String, key: String?) async throws { throw LocalModelError.unsupported }
}

private struct StatusTitle: NSViewRepresentable {
    let style: MenuBarStyle
    var usageColors = true
    var warningSample = false
    var models = false
    private var title: NSAttributedString {
        MenuBarRenderer.title(cpu: warningSample ? 59 : 12, ram: warningSample ? 85 : 48,
                              gpu: warningSample ? 65 : 8, style: style, usageColors: usageColors,
                              omlxSpeed: models ? "42.5" : nil, omlxHistory: [18, 23, 21, 30, nil, 27, 34, 39, 35, 42.5])
    }
    func makeNSView(context: Context) -> NSTextField { NSTextField(labelWithAttributedString: title) }
    func updateNSView(_ view: NSTextField, context: Context) { view.attributedStringValue = title }
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSTextField, context: Context) -> CGSize? {
        nsView.fittingSize
    }
}

private struct MenuSamples: View {
    var colors = false
    var models = false
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if colors {
                row("Usage colors on", style: .meters, enabled: true)
                row("Usage colors off", style: .meters, enabled: false)
            } else {
                row("Text", style: .text)
                row("Symbols", style: .symbols)
                row("Micro meters", style: .meters)
            }
        }
        .padding(24)
        .frame(width: 600, alignment: .leading)
        .background(Color(nsColor: .windowBackgroundColor))
    }
    private func row(_ name: String, style: MenuBarStyle, enabled: Bool = true) -> some View {
        HStack {
            Text(name).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                .frame(width: 135, alignment: .leading)
            Spacer(minLength: 12)
            StatusTitle(style: style, usageColors: enabled, warningSample: colors, models: models).fixedSize()
        }
    }
}

@main
struct DocumentationCapture {
    @MainActor static func main() throws {
        let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        if ProcessInfo.processInfo.environment["METERS_DOCS_MODELS"] == "1" {
            try captureModels(output: output)
            return
        }
        let expandedDetails = ProcessInfo.processInfo.environment["METERS_DOCS_EXPANDED"] == "1"
        for scheme in [ColorScheme.light, .dark] {
            let dark = scheme == .dark
            app.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            let suite = "Meters.DocumentationCapture.\(scheme)"
            let defaults = UserDefaults(suiteName: suite)!
            defaults.removePersistentDomain(forName: suite)
            defer { defaults.removePersistentDomain(forName: suite) }
            Prefs.migrate(in: defaults)
            for layout in PopoverLayout.allCases {
                if expandedDetails && layout != .compact { continue }
                defaults.set(layout.rawValue, forKey: Prefs.popoverLayoutKey)
                let modes = expandedDetails ? ["details"] : ["layout", "customize"]
                for mode in modes {
                    // One compact Customize view documents the shared controls for every layout.
                    if mode == "customize" && layout != .compact { continue }
                    let state = PopoverPresentation()
                    state.maximumHeight = 700
                    if mode == "customize" { state.openCustomization() }
                    let image = captureStats(state: state, defaults: defaults, scheme: scheme)
                    let name = mode == "layout" ? "\(layout.rawValue)-\(scheme)" : "\(mode)-\(scheme)"
                    try save(frame(image, dark: dark), to: output.appendingPathComponent(name + ".png"))
                }
            }
            if expandedDetails { continue }
            for colors in [false, true] {
                let image = capture(MenuSamples(colors: colors).environment(\.colorScheme, scheme))
                try save(frame(image, dark: dark, arrow: false),
                         to: output.appendingPathComponent("\(colors ? "usage-colors" : "menu-styles")-\(scheme).png"))
            }
            defaults.set(PopoverLayout.activity.rawValue, forKey: Prefs.popoverLayoutKey)
            let missing = SystemMonitor()
            missing.gpu = nil; missing.gpuMemoryGB = nil
            missing.efficiencyCPU = nil; missing.performanceCPU = nil
            missing.gpuHistory = Array(repeating: nil, count: 60)
            missing.gpuMemoryHistory = Array(repeating: nil, count: 60)
            let image = captureStats(state: PopoverPresentation(), defaults: defaults, scheme: scheme, monitor: missing)
            try save(frame(image, dark: dark), to: output.appendingPathComponent("unavailable-\(scheme).png"))
        }
        print("Captured documentation UI in light and dark appearance\(expandedDetails ? " (expanded details)" : "")")
    }

    @MainActor private static func captureModels(output: URL) throws {
        for scheme in [ColorScheme.light, .dark] {
            let dark = scheme == .dark
            NSApplication.shared.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            let suite = "Meters.Documentation.Models.\(scheme)"
            let defaults = UserDefaults(suiteName: suite)!
            defaults.removePersistentDomain(forName: suite)
            defer { defaults.removePersistentDomain(forName: suite) }
            defaults.set(true, forKey: ModelPrefs.enabledKey)
            defaults.set(true, forKey: ModelPrefs.controlsKey)
            defaults.set(PopoverLayout.compact.rawValue, forKey: Prefs.popoverLayoutKey)
            for sample in ["connected", "offline", "auth", "empty"] {
                let store = LocalModelsStore(defaults: defaults, client: DocumentationModelClient(state: sample),
                                             credentials: DocumentationModelKeys(), automaticallyPoll: false)
                var ready = false
                Task { await store.refresh(); ready = true }
                while !ready { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
                let view = LocalModelsView(store: store, configure: {}).padding(14).frame(width: 316)
                    .background(Color(nsColor: .windowBackgroundColor)).environment(\.colorScheme, scheme)
                try save(frame(capture(view), dark: dark), to: output.appendingPathComponent("models-\(sample)-\(scheme).png"))
                if sample == "connected" {
                    let state = PopoverPresentation(); state.maximumHeight = 560
                    try save(frame(captureStats(state: state, defaults: defaults, scheme: scheme, models: store), dark: dark),
                             to: output.appendingPathComponent("models-panel-\(scheme).png"))
                    let customize = AppearanceSettingsView(localModels: store).padding(14).frame(width: 316)
                        .defaultAppStorage(defaults).background(Color(nsColor: .windowBackgroundColor)).environment(\.colorScheme, scheme)
                    try save(frame(capture(customize), dark: dark), to: output.appendingPathComponent("models-customize-\(scheme).png"))
                    let settings = ModelConnectionSettingsView(store: store, close: {}).padding(14).frame(width: 316)
                        .background(Color(nsColor: .windowBackgroundColor)).environment(\.colorScheme, scheme)
                    try save(frame(capture(settings), dark: dark), to: output.appendingPathComponent("models-settings-\(scheme).png"))
                    let omlxSettings = ModelConnectionSettingsView(store: store, initialProvider: .omlx, close: {})
                        .padding(14).frame(width: 316)
                        .background(Color(nsColor: .windowBackgroundColor)).environment(\.colorScheme, scheme)
                    try save(frame(capture(omlxSettings), dark: dark), to: output.appendingPathComponent("models-settings-omlx-\(scheme).png"))
                }
            }
            try save(frame(capture(MenuSamples(models: true).environment(\.colorScheme, scheme)), dark: dark, arrow: false),
                     to: output.appendingPathComponent("models-menu-\(scheme).png"))
        }
        print("Captured isolated local-model UI fixtures")
    }

    @MainActor private static func settle() { RunLoop.main.run(until: Date().addingTimeInterval(0.18)) }

    @MainActor private static func captureStats(state: PopoverPresentation, defaults: UserDefaults,
                                               scheme: ColorScheme, monitor: SystemMonitor? = nil, models: LocalModelsStore? = nil) -> NSImage {
        let window = window()
        let root = StatsView(monitor: monitor ?? SystemMonitor(), presentation: state,
                             localModels: models ?? LocalModelsStore(defaults: defaults, credentials: DocumentationModelKeys(), automaticallyPoll: false)) { size in
            DispatchQueue.main.async { window.setContentSize(size) }
        }
        .defaultAppStorage(defaults)
        .background(Color(nsColor: .windowBackgroundColor))
        .environment(\.colorScheme, scheme)
        let host = NSHostingView(rootView: root)
        window.contentView = host
        window.orderFrontRegardless()
        settle()
        let image = snapshot(host)
        window.orderOut(nil)
        return image
    }

    @MainActor private static func capture<V: View>(_ view: V) -> NSImage {
        let window = window()
        let host = NSHostingView(rootView: view)
        window.contentView = host
        window.orderFrontRegardless()
        settle()
        window.setContentSize(host.fittingSize)
        settle()
        let image = snapshot(host)
        window.orderOut(nil)
        return image
    }

    @MainActor private static func window() -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 316, height: 534),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSApplication.shared.appearance
        window.isReleasedWhenClosed = false
        return window
    }

    @MainActor private static func snapshot(_ host: NSView) -> NSImage {
        host.layoutSubtreeIfNeeded(); host.display()
        let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let image = NSImage(size: host.bounds.size)
        image.addRepresentation(bitmap)
        return image
    }

    @MainActor private static func canvas(_ size: NSSize, draw: () -> Void) -> NSImage {
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2),
                                     pixelsHigh: Int(size.height * 2), bitsPerSample: 8, samplesPerPixel: 4,
                                     hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                     bytesPerRow: 0, bitsPerPixel: 0)!
        bitmap.size = size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        // bitmap.size already establishes the 2× point-to-pixel transform.
        draw()
        NSGraphicsContext.restoreGraphicsState()
        let image = NSImage(size: size)
        image.addRepresentation(bitmap)
        return image
    }

    @MainActor private static func panel(_ image: NSImage, rect: NSRect, dark: Bool, arrow: Bool = true) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 13, yRadius: 13)
        if arrow {
            let mid = rect.midX
            let tip = NSBezierPath()
            tip.move(to: NSPoint(x: mid - 8, y: rect.maxY - 1))
            tip.line(to: NSPoint(x: mid, y: rect.maxY + 7))
            tip.line(to: NSPoint(x: mid + 8, y: rect.maxY - 1))
            tip.close()
            path.append(tip)
        }
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(dark ? 0.25 : 0.13)
        shadow.shadowBlurRadius = 20
        shadow.shadowOffset = NSSize(width: 0, height: -6)
        shadow.set()
        (dark ? NSColor(white: 0.12, alpha: 1) : .white).setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect: rect, xRadius: 13, yRadius: 13).addClip()
        image.draw(in: rect)
        NSGraphicsContext.restoreGraphicsState()
        NSColor(white: dark ? 1 : 0, alpha: dark ? 0.12 : 0.08).setStroke()
        path.lineWidth = 0.5
        path.stroke()
    }

    @MainActor private static func frame(_ image: NSImage, dark: Bool, arrow: Bool = true) -> NSImage {
        let size = NSSize(width: image.size.width + 40, height: image.size.height + 52)
        return canvas(size) {
            (dark ? NSColor(white: 0.07, alpha: 1) : NSColor(white: 0.96, alpha: 1)).setFill()
            NSRect(origin: .zero, size: size).fill()
            panel(image, rect: NSRect(x: 20, y: 24, width: image.size.width, height: image.size.height), dark: dark, arrow: arrow)
        }
    }

    private static func save(_ image: NSImage, to url: URL) throws {
        let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil)!
        let bitmap = NSBitmapImageRep(cgImage: cg)
        try bitmap.representation(using: .png, properties: [:])!.write(to: url)
    }
}
