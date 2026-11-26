import Foundation
import Security
import LocalAuthentication

nonisolated protocol ModelCredentialStoring {
    func read(_ provider: ModelProvider) throws -> String?
    func save(_ value: String, for provider: ModelProvider) throws
    func remove(_ provider: ModelProvider) throws
}

nonisolated struct KeychainModelCredentials: ModelCredentialStoring {
    private let service = (Bundle.main.bundleIdentifier ?? "Meters") + ".LocalModels"
    private func query(_ provider: ModelProvider) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service, kSecAttrAccount as String: provider.rawValue]
    }
    func read(_ provider: ModelProvider) throws -> String? {
        var query = query(provider)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        // Background polling must never repeatedly prompt for a locked/denied key.
        let authentication = LAContext()
        authentication.interactionNotAllowed = true
        query[kSecUseAuthenticationContext as String] = authentication
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data,
              let key = String(data: data, encoding: .utf8) else { throw LocalModelError.credential }
        return key
    }
    func save(_ value: String, for provider: ModelProvider) throws {
        let attributes = [kSecValueData as String: Data(value.utf8)]
        let result = SecItemUpdate(query(provider) as CFDictionary, attributes as CFDictionary)
        if result == errSecItemNotFound {
            let new = query(provider).merging(attributes, uniquingKeysWith: { _, new in new })
            guard SecItemAdd(new as CFDictionary, nil) == errSecSuccess else { throw LocalModelError.credential }
        } else if result != errSecSuccess { throw LocalModelError.credential }
    }
    func remove(_ provider: ModelProvider) throws {
        let status = SecItemDelete(query(provider) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw LocalModelError.credential }
    }
}
