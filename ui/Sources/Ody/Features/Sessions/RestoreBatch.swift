import OdyIdentity

package struct RestoreBatch: Equatable, Sendable {
    package let window: WindowID
    package let context: ContextID
    package let sessions: [TabSessionID]

    package init(window: WindowID, context: ContextID, sessions: [TabSessionID]) {
        self.window = window
        self.context = context
        self.sessions = sessions
    }
}

package enum RestoreVerdict: String, Equatable, Sendable, Codable {
    case bound
    case unmatched
    case wrongContext
    case duplicatePage
    case duplicateContent
    case retired
    case refused
}

package struct RestoreOutcome: Equatable, Sendable, Codable {
    package let window: WindowID
    package let context: ContextID
    package let isRepeat: Bool
    package let verdicts: [RestoreVerdict]
    package let bound: [ContentID]
    package let retiredAfter: Int
}

@MainActor
package protocol RestoreMatching: AnyObject {
    func register(_ window: WindowID, in context: ContextID)
    func resolve(_ batch: RestoreBatch, accepts: (ContentID) -> Bool) -> [ContentID?]
    func fallback(_ content: ContentID, in context: ContextID)
}
