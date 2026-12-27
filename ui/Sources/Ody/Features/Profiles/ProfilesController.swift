import Observation
import OdyIdentity

@MainActor
package protocol ProfilesHost: AnyObject {
    var defaultProfile: ProfileID { get }
    var frontProfile: ProfileID? { get }
    func deletionFacts(of profile: ProfileID) -> ProfileDeletionFacts
    func remove(_ profile: ProfileID) -> Bool
}

@MainActor
@Observable
package final class ProfilesController {
    @ObservationIgnored package weak var host: (any ProfilesHost)?

    package init() {}

    package func facts(of profile: ProfileID) -> ProfileDeletionFacts? { host?.deletionFacts(of: profile) }

    package func block(deleting profile: ProfileID) -> ProfileDeletionBlock? {
        guard let host else { return .refused }
        return host.deletionFacts(of: profile).block
    }

    package func delete(_ profile: ProfileID) -> ProfileDeletionBlock? {
        guard let host else { return .refused }
        if let block = host.deletionFacts(of: profile).block { return block }
        return host.remove(profile) ? nil : .refused
    }

    package var shownAfterDeletion: ProfileID? { host.map { $0.frontProfile ?? $0.defaultProfile } }
}
