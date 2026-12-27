import Foundation
import ODK
import OdyApplication

@MainActor
final class PageLocks {
    private var seen: [UUID: (url: URL?, state: URLLockState)] = [:]

    func isUnlocked(_ page: any Page) -> Bool {
        if case .unlockedForAuthenticationFlow = seen[page.id]?.state { true } else { false }
    }

    func update(_ page: any Page, initial: URL?, saved: URL?) {
        let known = seen[page.id] ?? (initial, .intrinsic)
        guard let url = page.committedURL, known.url != url else { return }
        seen[page.id] = (
            url,
            known.state.updated(
                from: known.url, to: url, savedURL: saved, registrableDomain: RegistrableDomain.of)
        )
    }

    func forget(_ page: UUID) {
        seen[page] = nil
    }
}
