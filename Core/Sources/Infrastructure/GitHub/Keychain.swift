import Foundation
import Security

/// Where the sign-in is kept between launches.
protocol SecretStore: Sendable {
    func read() -> Data?
    func write(_ secret: Data) -> Bool
    func delete()
}

/// One item in the Keychain, which stays on this device.
struct Keychain: SecretStore {
    let service: String

    func read() -> Data? {
        var query = item
        query[kSecReturnData] = true
        var result: CFTypeRef?
        SecItemCopyMatching(query as CFDictionary, &result)
        return result as? Data
    }

    func write(_ secret: Data) -> Bool {
        let update = SecItemUpdate(item as CFDictionary, [kSecValueData: secret] as CFDictionary)
        guard update == errSecItemNotFound else { return update == errSecSuccess }

        var new = item
        new[kSecValueData] = secret
        new[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(new as CFDictionary, nil) == errSecSuccess
    }

    func delete() {
        SecItemDelete(item as CFDictionary)
    }

    private var item: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: "github.com"]
    }
}
