import Foundation
import Security

private final class FakeKeychain {
    var allowed = true
    var readStatus: OSStatus = errSecSuccess
    var updateStatus: OSStatus?
    var switchStatus: OSStatus = errSecSuccess
    var values = ["open-key": "old-key"]
    var reads = 0, adds = 0, deletes = 0
    var seenInteraction: [Bool] = []

    var backend: CredentialVault.Backend {
        .init(interaction: { (errSecSuccess, self.allowed) }, setInteraction: {
            if self.switchStatus == errSecSuccess { self.allowed = $0 }
            return self.switchStatus
        }, read: { query in
            self.reads += 1
            self.seenInteraction.append(self.allowed)
            let key = (query as NSDictionary)[kSecAttrAccount] as! String
            if self.readStatus != errSecSuccess { return (self.readStatus, nil) }
            guard let value = self.values[key] else { return (errSecItemNotFound, nil) }
            return (errSecSuccess, Data(value.utf8))
        }, update: { query, attributes in
            let key = (query as NSDictionary)[kSecAttrAccount] as! String
            if let status = self.updateStatus { return status }
            guard self.values[key] != nil else { return errSecItemNotFound }
            self.values[key] = String(decoding: (attributes as NSDictionary)[kSecValueData] as! Data, as: UTF8.self)
            return errSecSuccess
        }, add: { attributes in
            self.adds += 1
            let item = attributes as NSDictionary
            self.values[item[kSecAttrAccount] as! String] = String(decoding: item[kSecValueData] as! Data, as: UTF8.self)
            return errSecSuccess
        }, delete: { query in
            self.deletes += 1
            let key = (query as NSDictionary)[kSecAttrAccount] as! String
            return self.values.removeValue(forKey: key) == nil ? errSecItemNotFound : errSecSuccess
        })
    }
}

@main struct VaultTests {
    static func main() {
        let fake = FakeKeychain()
        let store = CredentialVault(backend: fake.backend)
        precondition(store.read("open-key").value == "old-key")
        precondition(fake.seenInteraction == [false] && fake.allowed)
        precondition(!store.read("missing").unavailable)

        fake.readStatus = errSecInteractionNotAllowed
        precondition(store.read("open-key").unavailable && fake.allowed)
        fake.readStatus = errSecSuccess
        _ = store.read("open-key", allowInteraction: true)
        precondition(fake.seenInteraction.last == true && fake.allowed)

        fake.allowed = false
        _ = store.read("open-key", allowInteraction: true)
        precondition(!fake.allowed && fake.seenInteraction.last == true)
        fake.allowed = true
        fake.switchStatus = errSecAuthFailed
        let reads = fake.reads
        precondition(store.read("open-key").unavailable && fake.reads == reads)
        fake.switchStatus = errSecSuccess

        fake.updateStatus = errSecAuthFailed
        precondition(store.set("open-key", "replacement", allowInteraction: true) == errSecAuthFailed)
        precondition(fake.values["open-key"] == "old-key" && fake.deletes == 0 && fake.adds == 0)
        fake.updateStatus = nil
        precondition(store.set("open-key", "new-key") == errSecSuccess)
        precondition(fake.values["open-key"] == "new-key" && fake.deletes == 0 && fake.adds == 0)
        precondition(store.set("jimaku", "token") == errSecSuccess && fake.adds == 1)
        precondition(store.set("jimaku", "") == errSecSuccess && fake.values["jimaku"] == nil)
        precondition(store.set("absent", "") == errSecSuccess)

        // Concurrent service reads cannot re-enable UI inside another read.
        let otherStore = CredentialVault(backend: fake.backend)
        DispatchQueue.concurrentPerform(iterations: 32) { index in
            _ = (index.isMultiple(of: 2) ? store : otherStore).read("open-key")
        }
        precondition(fake.seenInteraction.suffix(32).allSatisfy { !$0 } && fake.allowed)
        print("Keychain regression checks passed: no background UI, restored state, denied writes preserve credentials.")
    }
}
