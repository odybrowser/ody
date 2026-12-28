package enum ProfileDeletionBlock: String, Equatable, Sendable, Codable {
    case isDefault
    case inUse
    case importing
    case movePending
    case refused

    package var explanation: String? {
        switch self {
        case .importing: "Ody is importing into this Profile. Delete it once the import is done."
        case .isDefault, .inUse, .movePending, .refused: nil
        }
    }

    package var keepsTheQuestionOpen: Bool { explanation != nil }
}

package struct ProfileDeletionFacts: Equatable, Sendable {
    package var isKnown: Bool
    package var isDefault: Bool
    package var spaces: Int
    package var windows: Int
    package var isImporting: Bool
    package var hasPendingMove: Bool

    package init(
        isKnown: Bool = true, isDefault: Bool, spaces: Int, windows: Int = 0, isImporting: Bool, hasPendingMove: Bool
    ) {
        self.isKnown = isKnown
        self.isDefault = isDefault
        self.spaces = spaces
        self.windows = windows
        self.isImporting = isImporting
        self.hasPendingMove = hasPendingMove
    }

    package var block: ProfileDeletionBlock? {
        guard isKnown else { return .refused }
        if isImporting { return .importing }
        if isDefault { return .isDefault }
        if spaces > 0 || windows > 0 { return .inUse }
        if hasPendingMove { return .movePending }
        return nil
    }
}
