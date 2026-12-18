import AuthenticationServices

/// Dia's `WebAuthenticationSessionAdapter`: what macOS hands the default browser for another app's
/// `ASWebAuthenticationSession`.
final class WebAuthenticationSessionAdapter: NSObject, ASWebAuthenticationSessionWebBrowserSessionHandling, Sendable {
    @MainActor private let handler: WebAuthenticationHandler
    @MainActor private var requests: [UUID: ASWebAuthenticationSessionRequest] = [:]

    @MainActor
    init(handler: WebAuthenticationHandler) {
        self.handler = handler
    }

    // macOS calls both on a thread of its own. The main queue keeps a cancel behind its begin.
    func begin(_ request: ASWebAuthenticationSessionRequest!) {
        nonisolated(unsafe) let request = request
        DispatchQueue.main.async { MainActor.assumeIsolated { if let request { self.start(request) } } }
    }

    func cancel(_ request: ASWebAuthenticationSessionRequest!) {
        guard let id = request?.uuid else { return }
        DispatchQueue.main.async { MainActor.assumeIsolated { self.handler.cancel(id) } }
    }

    @MainActor
    private func start(_ request: ASWebAuthenticationSessionRequest) {
        guard Self.hasSupportedCallback(request) else {
            return request.cancelWithError(Self.error("Unsupported callback URL scheme"))
        }
        let id = request.uuid
        requests[id] = request
        handler.begin(
            WebAuthenticationRequest(
                id: id, url: request.url, shouldUseEphemeralSession: request.shouldUseEphemeralSession,
                matchesCallback: { [weak self] url in
                    self?.requests[id].map { Self.callback(of: $0, matches: url) } ?? false
                },
                didFinish: { [weak self] outcome in
                    guard let request = self?.requests.removeValue(forKey: id) else { return }
                    switch outcome {
                    case .completed(let url): request.complete(withCallbackURL: url)
                    case .rejected(let reason): request.cancelWithError(Self.error(reason))
                    case .canceled: request.cancelWithError(Self.error(nil))
                    }
                }))
    }

    /// As Dia's: the system's matcher where there is one, else the scheme, which must not be one a page reaches in
    /// the ordinary way.
    private static func hasSupportedCallback(_ request: ASWebAuthenticationSessionRequest) -> Bool {
        if #available(macOS 14.4, *), request.callback != nil { return true }
        guard let scheme = request.callbackURLScheme?.lowercased() else { return false }
        return !reservedSchemes.contains(scheme) && !reservedPrefixes.contains { scheme.hasPrefix($0) }
    }

    private static func callback(of request: ASWebAuthenticationSessionRequest, matches url: URL) -> Bool {
        if #available(macOS 14.4, *), let callback = request.callback { return callback.matchesURL(url) }
        guard let scheme = request.callbackURLScheme, let found = url.scheme else { return false }
        return found.lowercased() == scheme.lowercased()
    }

    /// Dia's list, with Ody's name where Dia has its own and Arc's.
    private static let reservedSchemes: Set<String> = [
        "ody", "chrome", "about", "blob", "data", "devtools", "file", "filesystem", "ftp", "http", "https",
        "javascript", "mailto", "sms", "tel", "view-source", "ws", "wss",
    ]
    private static let reservedPrefixes = ["ody-", "chrome-"]

    /// As Dia's: every refusal and cancellation is a cancelled login, with the reason as its description.
    private static func error(_ reason: String?) -> NSError {
        NSError(
            domain: ASWebAuthenticationSessionErrorDomain,
            code: ASWebAuthenticationSessionError.canceledLogin.rawValue,
            userInfo: reason.map { [NSLocalizedDescriptionKey: $0] } ?? [:])
    }
}
