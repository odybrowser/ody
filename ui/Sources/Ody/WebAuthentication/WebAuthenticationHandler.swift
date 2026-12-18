import Foundation

/// Dia's `WebAuthenticationRequest`.
struct WebAuthenticationRequest {
    let id: UUID
    let url: URL
    let shouldUseEphemeralSession: Bool
    let matchesCallback: @MainActor (URL) -> Bool
    let didFinish: @MainActor (WebAuthenticationOutcome) -> Void
}

/// Dia's `WebAuthenticationOutcome`.
enum WebAuthenticationOutcome {
    case completed(URL)
    case rejected(reason: String)
    case canceled
}

/// Dia's `WebAuthenticationHandler`: another app's web sign-in, from its request to the tab that shows it.
@MainActor
final class WebAuthenticationHandler {
    @MainActor
    protocol Delegate: AnyObject {
        /// Nil when no tab opened. The result closes what was opened; `onClose` is for a tab that went another way.
        func openSystemAuthenticationTab(
            url: URL, handleCallback: @escaping @MainActor (URL) -> Bool, onClose: @escaping @MainActor () -> Void
        ) async -> (@MainActor () -> Void)?
    }

    private struct Session {
        let request: WebAuthenticationRequest
        var close: (@MainActor () -> Void)?
        var openingTask: Task<Void, Never>?
    }

    weak var delegate: (any Delegate)?
    private var sessions: [UUID: Session] = [:]

    func begin(_ request: WebAuthenticationRequest) {
        // As Dia, which declares no ephemeral sessions and refuses one asked for anyway.
        guard !request.shouldUseEphemeralSession else {
            return request.didFinish(.rejected(reason: "This sign-in request isn't supported in Ody."))
        }
        sessions[request.id] = Session(request: request)
        sessions[request.id]?.openingTask = Task { [weak self] in await self?.open(request) }
    }

    func cancel(_ id: UUID) {
        sessions[id]?.openingTask?.cancel()
        finish(id, .canceled)
    }

    private func open(_ request: WebAuthenticationRequest) async {
        let id = request.id
        let close = await delegate?.openSystemAuthenticationTab(
            url: request.url,
            handleCallback: { [weak self] url in self?.handleCallback(url, for: id) ?? false },
            onClose: { [weak self] in self?.finish(id, .canceled) })
        guard sessions[id] != nil else {
            close?()
            return
        }
        guard let close else {
            return finish(id, .rejected(reason: "Ody couldn't open the sign-in page. Try again."))
        }
        sessions[id]?.close = close
    }

    private func handleCallback(_ url: URL, for id: UUID) -> Bool {
        guard let session = sessions[id], session.request.matchesCallback(url) else { return false }
        finish(id, .completed(url))
        return true
    }

    private func finish(_ id: UUID, _ outcome: WebAuthenticationOutcome) {
        guard let session = sessions.removeValue(forKey: id) else { return }
        session.request.didFinish(outcome)
        session.close?()
    }
}
