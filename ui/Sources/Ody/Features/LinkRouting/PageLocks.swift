import Foundation
import OdyIdentity

@MainActor
package final class PageLocks {
    private var seen: [PageID: (url: URL?, state: URLLockState)] = [:]
    private let registrableDomain: (String) -> String?

    package init(registrableDomain: @escaping (String) -> String?) {
        self.registrableDomain = registrableDomain
    }

    package func isUnlocked(_ page: PageID) -> Bool {
        if case .unlockedForAuthenticationFlow = seen[page]?.state { true } else { false }
    }

    package func update(_ page: PageID, committed url: URL?, initial: URL?, saved: URL?) {
        let known = seen[page] ?? (initial, .intrinsic)
        guard let url, known.url != url else { return }
        seen[page] = (
            url,
            known.state.updated(from: known.url, to: url, savedURL: saved, registrableDomain: registrableDomain)
        )
    }

    package func forget(_ page: PageID) {
        seen[page] = nil
    }
}
