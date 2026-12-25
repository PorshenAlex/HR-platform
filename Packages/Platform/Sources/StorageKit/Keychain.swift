import Foundation
import Security

public enum Keychain {
    public enum KeyError: Error { case unavailable, signingFailed }

    /// The provisioning channel owns creation and rotation. Private key bytes never leave Keychain.
    public static func signRS256(_ message: Data, tag: String) throws -> Data {
        let query: [CFString: Any] = [
            kSecClass: kSecClassKey,
            kSecAttrApplicationTag: Data(tag.utf8),
            kSecAttrKeyClass: kSecAttrKeyClassPrivate,
            kSecAttrKeyType: kSecAttrKeyTypeRSA,
            kSecReturnRef: true,
            kSecMatchLimit: kSecMatchLimitOne
        ]
        var value: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &value) == errSecSuccess,
              let value, CFGetTypeID(value) == SecKeyGetTypeID()
        else { throw KeyError.unavailable }
        let privateKey = value as! SecKey
        guard let signature = SecKeyCreateSignature(
            privateKey, .rsaSignatureMessagePKCS1v15SHA256, message as CFData, nil
        ) else { throw KeyError.signingFailed }
        return signature as Data
    }
}
