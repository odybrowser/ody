import Foundation
import OdyDomain
import OdyIdentity

package enum ClosedItem: Hashable, Sendable {
    case tab(ClosedTab)
    case content(ClosedContent)

    package var contents: [ContentID] {
        switch self {
        case .tab(let closed): closed.tab.contents.ids.elements
        case .content(let closed): [closed.content.id]
        }
    }

    package var tab: TabID {
        switch self {
        case .tab(let closed): closed.tab.id
        case .content(let closed): closed.tab
        }
    }

    package var root: ContainerKey {
        switch self {
        case .tab(let closed): closed.root
        case .content(let closed): closed.root
        }
    }

    package func reopening(fallback: ContainerKey, from window: WindowID) -> TabEdit {
        switch self {
        case .tab(let closed): .reopen(closed, fallback: fallback)
        case .content(let closed): .reopenContent(closed, fallback: fallback, from: window)
        }
    }
}

package struct CloseGroup: Identifiable, Sendable {
    package let id: UUID
    package let context: ContextID
    package let name: String
    package let focused: ContentID?
    package var items: [ClosedItem]
    package var handles: [ContentID: ClosedPageSessionID]
    package var recloses: [Reclose] = []
}

package struct Reopened: Equatable, Sendable, Codable {
    package var context: ContextID
    package var restored: [TabID] = []
    package var contents: [ContentID] = []
    package var alreadyOpen: [TabID] = []
    package var kept: [TabID] = []
    package var focused: ContentID?
    package var handles: [ContentID: ClosedPageSessionID] = [:]
    package var revision: Revision?
}
