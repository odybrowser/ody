import Foundation

package enum URLLockState: Equatable {
    case intrinsic
    case unlockedForAuthenticationFlow(entryURL: URL)

    package func updated(
        from old: URL?, to new: URL?, savedURL: URL?, registrableDomain: (String) -> String?
    ) -> URLLockState {
        switch self {
        case .intrinsic:
            guard let old, let new, old.host != new.host,
                KnownAuthFlow.isKnown(new, from: old, registrableDomain: registrableDomain)
            else { return self }
            return .unlockedForAuthenticationFlow(entryURL: old)
        case .unlockedForAuthenticationFlow(let entryURL):
            guard let host = new?.host, host == entryURL.host || host == savedURL?.host else { return self }
            return .intrinsic
        }
    }
}
