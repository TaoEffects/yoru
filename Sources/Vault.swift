import Foundation
import Security

/// File-based macOS keychain access. Background reads must never display a dialog.
final class CredentialVault {
    struct Read {
        var value: String
        var status: OSStatus
        var unavailable: Bool { status != errSecSuccess && status != errSecItemNotFound }
    }

    struct Backend {
        var interaction: () -> (OSStatus, Bool)
        var setInteraction: (Bool) -> OSStatus
        var read: (CFDictionary) -> (OSStatus, Data?)
        var update: (CFDictionary, CFDictionary) -> OSStatus
        var add: (CFDictionary) -> OSStatus
        var delete: (CFDictionary) -> OSStatus

        static let system = Backend(
            interaction: {
                var allowed = DarwinBoolean(false)
                let status = SecKeychainGetUserInteractionAllowed(&allowed)
                return (status, allowed.boolValue)
            },
            setInteraction: { SecKeychainSetUserInteractionAllowed($0) },
            read: { query in
                var result: CFTypeRef?
                let status = SecItemCopyMatching(query, &result)
                return (status, result as? Data)
            },
            update: { SecItemUpdate($0, $1) },
            add: { SecItemAdd($0, nil) },
            delete: { SecItemDelete($0) }
        )
    }

    // The legacy interaction switch is process-wide. Serialize every Yoru keychain
    // operation and restore its previous value, including on failure. SecItem's
    // newer UI flags alone do not suppress file-based keychain dialogs on macOS.
    private static let lock = NSLock()
    private let backend: Backend
    private let service: String

    init(service: String = "io.github.taoeffects.yoru", backend: Backend = .system) {
        self.service = service
        self.backend = backend
    }

    private func access<T>(allowInteraction: Bool, failure: (OSStatus) -> T, operation: () -> T) -> T {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        let (status, previous) = backend.interaction()
        guard status == errSecSuccess else { return failure(status) }
        if previous != allowInteraction {
            let changed = backend.setInteraction(allowInteraction)
            guard changed == errSecSuccess else { return failure(changed) }
        }
        defer { if previous != allowInteraction { _ = backend.setInteraction(previous) } }
        return operation()
    }

    private func query(_ key: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: key]
    }

    func read(_ key: String, allowInteraction: Bool = false) -> Read {
        access(allowInteraction: allowInteraction, failure: { Read(value: "", status: $0) }) {
            var search = query(key)
            search[kSecReturnData] = true
            search[kSecMatchLimit] = kSecMatchLimitOne
            let (status, data) = backend.read(search as CFDictionary)
            return Read(value: status == errSecSuccess ? data.map { String(decoding: $0, as: UTF8.self) } ?? "" : "",
                        status: status)
        }
    }

    @discardableResult
    func set(_ key: String, _ value: String, allowInteraction: Bool = false) -> OSStatus {
        access(allowInteraction: allowInteraction, failure: { $0 }) {
            let search = query(key)
            if value.isEmpty {
                let status = backend.delete(search as CFDictionary)
                return status == errSecItemNotFound ? errSecSuccess : status
            }
            let data = Data(value.utf8)
            let status = backend.update(search as CFDictionary, [kSecValueData: data] as CFDictionary)
            guard status == errSecItemNotFound else { return status }
            var item = search
            item[kSecValueData] = data
            return backend.add(item as CFDictionary)
        }
    }
}

enum Vault {
    private static let store = CredentialVault()
    static func get(_ key: String) -> String { store.read(key).value }
    static func read(_ key: String, allowInteraction: Bool = false) -> CredentialVault.Read {
        store.read(key, allowInteraction: allowInteraction)
    }
    @discardableResult
    static func set(_ key: String, _ value: String, allowInteraction: Bool = false) -> OSStatus {
        store.set(key, value, allowInteraction: allowInteraction)
    }
}
