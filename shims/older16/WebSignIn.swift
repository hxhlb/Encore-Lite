// _AuthenticationServices_SwiftUI of iOS 16.4: signing in from a view through the environment.
import AuthenticationServices
import SwiftUI

@MainActor private final class EncoreAnchor: NSObject, ASWebAuthenticationPresentationContextProviding,
    ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    static var active: Set<EncoreAnchor> = []
    var finish: ((Result<ASAuthorization, any Error>) -> Void)?
    private var window: UIWindow {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return (scenes.first { $0.activationState == .foregroundActive } ?? scenes.first)?.keyWindow ?? UIWindow()
    }
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor { window }
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor { window }
    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        finish?(.success(authorization))
        finish = nil
    }
    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: any Error) {
        finish?(.failure(error))
        finish = nil
    }
}

@MainActor public struct WebAuthenticationSession: Sendable {
    public struct BrowserSession: Sendable {
        let isEphemeral: Bool
        public static var ephemeral: BrowserSession { BrowserSession(isEphemeral: true) }
        public static var shared: BrowserSession { BrowserSession(isEphemeral: false) }
    }
    nonisolated init() {}
    public func authenticate(using url: URL, callbackURLScheme: String, preferredBrowserSession: BrowserSession? = nil) async throws -> URL {
        let anchor = EncoreAnchor()
        EncoreAnchor.active.insert(anchor)
        defer { EncoreAnchor.active.remove(anchor) }
        var session: ASWebAuthenticationSession?
        defer { session = nil }
        return try await withCheckedThrowingContinuation { continuation in
            let made = ASWebAuthenticationSession(url: url, callbackURLScheme: callbackURLScheme) { url, error in
                if let url { continuation.resume(returning: url) }
                else { continuation.resume(throwing: error ?? ASWebAuthenticationSessionError(.canceledLogin)) }
            }
            made.presentationContextProvider = anchor
            made.prefersEphemeralWebBrowserSession = preferredBrowserSession?.isEphemeral ?? false
            session = made
            if !made.start() { made.cancel() }
        }
    }
    /// iOS 17.4: a web address of the app's own can end it too. Apps use this with iOS 16's WebAuthenticationSession as well, so
    /// nothing is read from it, and its BrowserSession, a single flag like the one here, is read as such.
    @available(iOS 17.4, macCatalyst 17.4, *)
    public func authenticate(using url: URL, callback: ASWebAuthenticationSession.Callback, preferredBrowserSession: BrowserSession? = nil, additionalHeaderFields: [String: String]) async throws -> URL {
        let anchor = EncoreAnchor()
        EncoreAnchor.active.insert(anchor)
        defer { EncoreAnchor.active.remove(anchor) }
        var session: ASWebAuthenticationSession?
        defer { session = nil }
        return try await withCheckedThrowingContinuation { continuation in
            let made = ASWebAuthenticationSession(url: url, callback: callback) { url, error in
                if let url { continuation.resume(returning: url) }
                else { continuation.resume(throwing: error ?? ASWebAuthenticationSessionError(.canceledLogin)) }
            }
            made.presentationContextProvider = anchor
            made.prefersEphemeralWebBrowserSession = preferredBrowserSession?.isEphemeral ?? false
            if !additionalHeaderFields.isEmpty, made.responds(to: NSSelectorFromString("setAdditionalHeaderFields:")) { made.setValue(additionalHeaderFields, forKey: "additionalHeaderFields") }
            session = made
            if !made.start() { made.cancel() }
        }
    }
}

public enum ASAuthorizationResult: @unchecked Sendable {
    case password(ASPasswordCredential)
    case appleID(ASAuthorizationAppleIDCredential)
    case passkeyAssertion(ASAuthorizationPlatformPublicKeyCredentialAssertion)
    case passkeyRegistration(ASAuthorizationPlatformPublicKeyCredentialRegistration)
    case securityKeyAssertion(ASAuthorizationSecurityKeyPublicKeyCredentialAssertion)
    case securityKeyRegistration(ASAuthorizationSecurityKeyPublicKeyCredentialRegistration)
}

@MainActor public struct AuthorizationController: Sendable {
    nonisolated init() {}
    private func perform(_ requests: [ASAuthorizationRequest], _ start: (ASAuthorizationController) -> Any) async throws -> ASAuthorizationResult {
        let anchor = EncoreAnchor(), controller = ASAuthorizationController(authorizationRequests: requests)
        controller.delegate = anchor
        controller.presentationContextProvider = anchor
        EncoreAnchor.active.insert(anchor)
        defer { EncoreAnchor.active.remove(anchor) }
        let authorization = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<ASAuthorization, any Error>) in
            anchor.finish = { continuation.resume(with: $0) }
            start(controller)
        }
        switch authorization.credential {
        case let value as ASPasswordCredential: return .password(value)
        case let value as ASAuthorizationAppleIDCredential: return .appleID(value)
        case let value as ASAuthorizationPlatformPublicKeyCredentialAssertion: return .passkeyAssertion(value)
        case let value as ASAuthorizationPlatformPublicKeyCredentialRegistration: return .passkeyRegistration(value)
        case let value as ASAuthorizationSecurityKeyPublicKeyCredentialAssertion: return .securityKeyAssertion(value)
        case let value as ASAuthorizationSecurityKeyPublicKeyCredentialRegistration: return .securityKeyRegistration(value)
        default: throw ASAuthorizationError(.unknown)
        }
    }
    public func performRequests(_ requests: [ASAuthorizationRequest]) async throws -> ASAuthorizationResult { try await perform(requests) { $0.performRequests() } }
    public func performRequest(_ request: ASAuthorizationRequest) async throws -> ASAuthorizationResult { try await performRequests([request]) }
    public func performRequests(_ requests: [ASAuthorizationRequest], options: ASAuthorizationController.RequestOptions) async throws -> ASAuthorizationResult {
        try await perform(requests) { $0.performRequests(options: options) }
    }
    public func performRequest(_ request: ASAuthorizationRequest, options: ASAuthorizationController.RequestOptions) async throws -> ASAuthorizationResult {
        try await performRequests([request], options: options)
    }
    public func performAutoFillAssistedRequests(_ requests: [ASAuthorizationRequest]) async throws -> ASAuthorizationResult {
        try await perform(requests) { $0.perform(NSSelectorFromString("performAutoFillAssistedRequests")) }     // the Mac SDK this is built with hides it
    }
    public func performAutoFillAssistedRequest(_ request: ASAuthorizationRequest) async throws -> ASAuthorizationResult {
        try await performAutoFillAssistedRequests([request])
    }
}
extension EnvironmentValues {
    public var webAuthenticationSession: WebAuthenticationSession { WebAuthenticationSession() }
    public var authorizationController: AuthorizationController { AuthorizationController() }
}
