package struct EditRejection: Error, Hashable, Sendable, Codable {
    package enum Reason: String, Hashable, Sendable, Codable {
        case unknownRecord
        case identityInUse
        case targetUnavailable
        case memberKind
        case cycle
        case folderDepth
        case managedFolder
        case managedTab
        case contentLimit
        case lastContent
        case sameTab
        case notShared
        case scope
        case layout
        case nothingToRestore
        case changedSince
        case directory
        case transferPending
        case storageBacklog
        case storageSuperseded
        case invariant
    }

    package let reason: Reason
    package let subject: String

    package init(_ reason: Reason, _ subject: String) {
        self.reason = reason
        self.subject = subject
    }
}
