import AuthorizationAPI
import Foundation
import NetworkKit

public struct AppBuild: Sendable {
    public let appID: String
    public let version: String
    public let build: String

    public init(appID: String, version: String, build: String) {
        self.appID = appID
        self.version = version
        self.build = build
    }
}

public struct LaunchpadVerifier: SessionVerifying {
    private let host: String
    private let build: AppBuild
    private let client: any HTTPClient
    private let assertion: @Sendable () throws -> String?

    public init(host: String, build: AppBuild, client: any HTTPClient,
                assertion: @escaping @Sendable () throws -> String?) {
        self.host = host
        self.build = build
        self.client = client
        self.assertion = assertion
    }

    public func invalidate() { client.invalidate() }

    public func verify() async throws -> Session {
        let request = try makeRequest()
        let (data, response): (Data, HTTPURLResponse)
        do {
            (data, response) = try await client.send(request)
        } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost,
                                              .timedOut, .cannotFindHost].contains(error.code) {
            throw LoginFailure.offline
        } catch {
            throw LoginFailure.unavailable
        }
        switch response.statusCode {
        case 401, 403: throw LoginFailure.accessDenied
        case 426: throw LoginFailure.updateRequired
        case 200..<300: break
        default: throw LoginFailure.unavailable
        }

        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data)
        else { throw LoginFailure.invalidResponse }
        guard envelope.success else {
            throw envelope.error?.code == "NO_ACCESS_TO_PILOT"
                ? LoginFailure.accessDenied : LoginFailure.unavailable
        }
        guard let data = envelope.data else { throw LoginFailure.invalidResponse }
        if let version = data.versionInfo, version.force && version.needUpdate {
            throw LoginFailure.updateRequired
        }
        guard data.authTokenInfo?.impersonated != true,
              data.authTokenInfo?.impersonatorId?.isEmpty != false
        else { throw LoginFailure.accessDenied }
        guard let person = data.user?.first(where: { $0.type == "P.BASIC" }),
              let id = person.personUuid, let tenant = person.tenant,
              !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !tenant.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { throw LoginFailure.invalidResponse }
        return Session(personID: id, tenant: tenant)
    }

    private func makeRequest() throws -> URLRequest {
        var url = URLComponents()
        url.scheme = "https"
        url.host = host
        url.path = "/api-mobile/launchpad/api/v5/init"
        url.queryItems = [
            URLQueryItem(name: "version", value: build.version),
            URLQueryItem(name: "build", value: build.build),
            URLQueryItem(name: "appid", value: build.appID)
        ]
        guard let endpoint = url.url, !build.appID.isEmpty, !build.version.isEmpty, !build.build.isEmpty
        else { throw LoginFailure.configuration }
        var request = URLRequest(url: endpoint)
        let trace = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        let span = String(UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased().prefix(16))
        request.allHTTPHeaderFields = [
            "Accept": "application/json", "Accept-Language": "ru-RU",
            "X-Device-Type": "IOS", "X-HRP-Device-Type": "iOS", "HRP-Device-Type": "mobile",
            "X-B3-TraceId": trace, "X-B3-SpanId": span,
            "x-client-traceid": trace, "x-client-spanid": span
        ]
        do {
            if let jwt = try assertion() {
                request.setValue(jwt, forHTTPHeaderField: "x-hrp-application-client")
            }
        } catch {
            throw LoginFailure.configuration
        }
        return request
    }
}

// Decode only the access decision and the account boundary, never the full HR profile.
private struct Envelope: Decodable {
    let success: Bool
    let data: Payload?
    let error: ServiceError?

    struct ServiceError: Decodable {
        let code: String?
    }
    struct Payload: Decodable {
        let versionInfo: Version?
        let user: [Person]?
        let authTokenInfo: TokenInfo?
    }
    struct Version: Decodable {
        let force: Bool
        let needUpdate: Bool
    }
    struct Person: Decodable {
        let type: String
        let personUuid: String?
        let tenant: String?
    }
    struct TokenInfo: Decodable {
        let impersonated: Bool?
        let impersonatorId: String?
    }
}
