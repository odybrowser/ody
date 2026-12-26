import Foundation

package enum ImportRecovery {
    package static func abandonedProfiles(
        pending: Set<UUID>, adopted: Set<UUID>, listed: Set<UUID>, default defaultProfile: UUID
    ) -> Set<UUID> {
        pending.filter { $0 != defaultProfile && !adopted.contains($0) && listed.contains($0) }
    }

    package static func clearsBeforeRestore(pending: Set<UUID>, adopted: Set<UUID>?) -> Bool {
        guard !pending.isEmpty else { return false }
        return adopted?.isDisjoint(with: pending) != true
    }

    package static func survives(
        destination: UUID, awaitingSpace: UUID?, profiles: Set<UUID>, spaces: Set<UUID>
    ) -> Bool {
        if let awaitingSpace, !spaces.contains(awaitingSpace) { return false }
        return profiles.contains(destination)
    }
}

package enum ImportError: LocalizedError {
    case invalid, version, noLinks, destination, profile, save, cleanup

    package var errorDescription: String? {
        switch self {
        case .invalid: "This sidebar is incomplete or damaged. Try a different Arc backup."
        case .version: "Ody can’t read this version of the Arc sidebar yet."
        case .noLinks: "No web links found. Choose Arc Data Export.md or a saved Arc sidebar."
        case .destination: "The destination changed. Review your Profile choices and try again."
        case .profile: "Ody couldn’t create a Profile. Your sidebar hasn’t changed."
        case .save: "Ody couldn’t save the import. Your sidebar hasn’t changed."
        case .cleanup: "Ody couldn’t finish cleaning up the last import. Restart Ody to try again."
        }
    }
}
