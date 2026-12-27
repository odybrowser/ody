import Foundation
import OdyIdentity

package struct ContentKey: Hashable, Sendable, Codable {
    package let context: ContextID
    package let content: ContentID

    package init(context: ContextID, content: ContentID) {
        self.context = context
        self.content = content
    }
}

package struct PeekAnchor: Hashable, Sendable, Codable {
    package let rawValue: UUID

    package init(_ rawValue: UUID) { self.rawValue = rawValue }
}

package enum PageRole: Hashable, Sendable, Codable {
    case content(ContentID)
    case peek(PeekAnchor)

    package var content: ContentID? {
        if case .content(let content) = self { content } else { nil }
    }

    package var anchor: PeekAnchor? {
        if case .peek(let anchor) = self { anchor } else { nil }
    }
}

package enum ContentPhase: String, Sendable, Codable {
    case creating
    case live
    case transferring
    case closing
}
