import SwiftUI

struct ModelConnectionSettingsView: View {
    @ObservedObject var store: LocalModelsStore
    @State private var provider: ModelProvider = .ollama
    var close: () -> Void

    init(store: LocalModelsStore, initialProvider: ModelProvider = .ollama, close: @escaping () -> Void) {
        self.store = store
        _provider = State(initialValue: initialProvider)
        self.close = close
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("Local connections").fontWeight(.semibold)
                Spacer()
                Button("Close", action: close).buttonStyle(.borderless)
            }
            Picker("Provider", selection: $provider) {
                ForEach(ModelProvider.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented).labelsHidden()
            ConnectionForm(store: store, provider: provider).id(provider)
        }
        .font(.system(size: 10))
        .padding(9).background(.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 6))
    }
}

private struct ConnectionForm: View {
    @ObservedObject var store: LocalModelsStore
    let provider: ModelProvider
    @State private var address: String
    @State private var newKey = ""
    @State private var removeKey = false
    @State private var result: String?
    @State private var failed = false

    init(store: LocalModelsStore, provider: ModelProvider) {
        self.store = store; self.provider = provider
        _address = State(initialValue: store.address(provider))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Server address").foregroundStyle(.secondary)
            TextField(provider.defaultAddress, text: $address)
                .textFieldStyle(.roundedBorder).autocorrectionDisabled()
                .accessibilityLabel("\(provider.title) server address")
            Text(provider == .omlx ? "Main API key" : "API key (optional)").foregroundStyle(.secondary)
            SecureField(store.hasSavedKey(provider) ? "Saved in Keychain" : "API key", text: $newKey)
                .textFieldStyle(.roundedBorder).disabled(removeKey)
                .accessibilityLabel("\(provider.title) API key")
            Text("Stored in macOS Keychain. Leave blank to keep an existing key.")
                .font(.system(size: 9)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Toggle("Remove saved key when saving", isOn: $removeKey).toggleStyle(.checkbox)
            HStack {
                Spacer()
                Button("Save connection") {
                    do {
                        try store.saveConnection(provider, address: address, newKey: newKey, removeKey: removeKey)
                        newKey = ""; removeKey = false; failed = false
                        result = "Connection saved. Checking server…"
                    } catch {
                        failed = true
                        result = (error as? LocalModelError ?? .credential).localizedDescription
                    }
                }
                .controlSize(.small)
            }
            if let result {
                Text(result).font(.system(size: 9))
                    .foregroundStyle(failed ? Color.red : .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
