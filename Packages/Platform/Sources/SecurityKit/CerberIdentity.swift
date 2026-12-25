import AuthorizationAPI
@preconcurrency import CerberSDK
import Foundation
import NetworkKit

public enum Environment: Sendable {
    case production
    #if DEBUG
    case ift, iftVPN, dev, devVPN, uat, uatVPN
    #endif

    public var host: String {
        switch self {
        case .production: "hr.sberbank.ru"
        #if DEBUG
        case .ift: "hr-ift.sberbank.ru"
        case .iftVPN: "internet.hr-ift.sberbank.ru"
        case .dev: "hr-dev.sberbank.ru"
        case .devVPN: "internet.hr-dev.sberbank.ru"
        case .uat: "hr-uat.sberbank.ru"
        case .uatVPN: "internet.hr-uat.sberbank.ru"
        #endif
        }
    }

    fileprivate var mode: CerberSDK.Mode {
        switch self {
        case .production: .prod
        #if DEBUG
        case .ift, .iftVPN, .devVPN: .majorCheck
        case .uatVPN: .majorGo
        case .dev, .uat: .prod
        #endif
        }
    }

    #if DEBUG
    public var cerberName: String {
        switch mode {
        case .majorCheck: "MajorCheck"
        case .majorGo: "MajorGo"
        case .prod: "Prod"
        default: mode.debugDescription
        }
    }
    #endif
}

@MainActor
public final class CerberIdentity: NSObject, IdentityProvider {
    public var onEvent: ((IdentityEvent) -> Void)?
    private let environment: Environment
    private let group: String?
    private let passwordless: Bool
    private var configured = false

    public init(environment: Environment, group: String?, passwordless: Bool = false) {
        self.environment = environment
        self.group = group
        self.passwordless = passwordless
    }

    public var isUnlocked: Bool {
        configured && Cerber.shared.sdkStatus.value == .unlocked && Cerber.shared.loginType != .undefined
    }

    public func start() {
        let sdk = Cerber.shared
        if !configured {
            sdk.options = SetupOptions(
                mode: environment.mode,
                loginOptions: [.pao],
                isPasswordlessEnabled: passwordless,
                jailbreakCheckerType: .full,
                accessGroupID: group,
                loggerOptions: [],
                enableTestSSLPinning: environment.mode != .prod,
                backupWindowTintColor: false
            )
            sdk.setDelegateManager(delegate: self, delegateQueue: .main)
            sdk.sberMagOptions = SberMAGOptions(
                enabled: true, unavailableProxyAction: nil, unavailablePolicyAction: nil
            )
            configured = true
        }
        sdk.start()
    }

    public func handle(_ url: URL) -> Bool {
        guard configured else { return false }
        return (try? Cerber.shared.tryHandleDeeplink(url: url)) == true
    }
}

// The SDK dispatches these callbacks to the main queue selected in start().
extension CerberIdentity: @preconcurrency CerberDelegate {
    public func willReplaceWindow() { onEvent?(.locked) }
    public func willReturnWindow() {}
    public func didReturnWindow() {}

    public func didLogin(data: CerberFinishedData) {
        onEvent?(data.loginType == .undefined ? .failed : .authenticated)
    }

    public func didFailLogin(errorCode: String, errorDescription: String, isFirstLogin: Bool) {
        onEvent?(.failed)
    }

    public func wipe(reason: String) { onEvent?(.wipe) }

    public func userChanged(completion: @escaping () -> Void) {
        completion()
        onEvent?(.userChanged)
    }

    public func didChangeDeviceType(type: CerberSDK.DeviceType, completion: @escaping () -> Void) {
        completion()
    }
}

public struct CerberClientIdentity: ClientIdentity {
    public init() {}

    public func credential(for challenge: URLAuthenticationChallenge) async -> URLCredential? {
        let (disposition, credential) = await Cerber.shared.didReceive(challenge: challenge)
        return disposition == .useCredential ? credential : nil
    }

    public func prepareRedirect(_ request: URLRequest) async throws -> URLRequest {
        try await Cerber.shared.sberMag.modify(request: request) ?? request
    }
}
