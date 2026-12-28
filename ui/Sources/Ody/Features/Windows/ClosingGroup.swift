import Foundation
import OdyIdentity

package enum CloseOutcome: Equatable, Sendable {
    case closed(ClosedPageSessionID?)
    case kept
    case released
    case busy
}

package struct ClosingResult: Equatable, Sendable {
    package let group: UUID
    package var closed: [PageRole] = []
    package var kept: [PageRole] = []
    package var released: [PageRole] = []
    package var busy: [PageRole] = []
    package var handles: [ContentID: ClosedPageSessionID] = [:]

    package init(group: UUID, closed: [PageRole] = [], handles: [ContentID: ClosedPageSessionID] = [:]) {
        self.group = group
        self.closed = closed
        self.handles = handles
    }

    package var closedContents: [ContentID] { closed.compactMap(\.content) }
    package var isCancelled: Bool { closed.isEmpty && released.isEmpty && !(kept.isEmpty && busy.isEmpty) }
}

struct ClosingGroup {
    struct Member {
        let role: PageRole
        var page: PageID?
        var outcome: CloseOutcome?
    }

    let id: UUID
    var members: [Member] = []
    var isSealed = false
    var finish: (@MainActor (ClosingResult) -> Void)?

    var result: ClosingResult? {
        guard isSealed, members.allSatisfy({ $0.outcome != nil }) else { return nil }
        var result = ClosingResult(group: id)
        for member in members {
            switch member.outcome {
            case .closed(let handle):
                result.closed.append(member.role)
                if let handle, let content = member.role.content { result.handles[content] = handle }
            case .kept: result.kept.append(member.role)
            case .busy: result.busy.append(member.role)
            case .released, nil: result.released.append(member.role)
            }
        }
        return result
    }
}
