import Foundation
import StorageKit

public struct ClientAssertion: Sendable {
    private let keyID: String
    private let keyTag: String

    public init(keyID: String, keyTag: String) {
        self.keyID = keyID
        self.keyTag = keyTag
    }

    public func make(appID: String, version: String, build: String) throws -> String? {
        if keyID.isEmpty && keyTag.isEmpty { return nil }
        guard !keyID.isEmpty, !keyTag.isEmpty else { throw Keychain.KeyError.unavailable }
        let header = ["kid": keyID, "alg": "RS256", "typ": "JWT"]
        let claims: [String: Any] = [
            "iss": "Pulse iOS", "sub": appID, "aud": "environmentInfo",
            "exp": Int(Date().timeIntervalSince1970) + 300,
            "client-info": [
                "name": "pulse", "platform": "iOS", "application-id": appID,
                "version": version, "build": build, "sbermag-supported": true
            ]
        ]
        let parts = try [header as [String: Any], claims].map {
            try JSONSerialization.data(withJSONObject: $0).base64URL
        }
        let input = parts.joined(separator: ".")
        let signature = try Keychain.signRS256(Data(input.utf8), tag: keyTag)
        return "\(input).\(signature.base64URL)"
    }
}

private extension Data {
    var base64URL: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
