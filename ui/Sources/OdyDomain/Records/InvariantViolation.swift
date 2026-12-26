package struct InvariantViolation: Error, Hashable, Sendable, Codable {
    package enum Rule: String, Hashable, Sendable, Codable {
        case uniqueRecords
        case uniqueSiblings
        case oneParent
        case reachable
        case rootSpace
        case rootWindow
        case rootScope
        case contextMode
        case oneOwnSpace
        case memberKind
        case folderDepth
        case managedFolder
        case oneOwner
        case contentCount
        case layout
        case parentIndex
        case ownerIndex
        case archivedActive
        case transfer
    }

    package let rule: Rule
    package let subject: String

    package init(_ rule: Rule, _ subject: String) {
        self.rule = rule
        self.subject = subject
    }
}
