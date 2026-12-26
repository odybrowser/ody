import OdyDomain

package struct PresentationChange: Equatable, Sendable {
    package enum Reason: String, Sendable, Codable {
        case selection
        case space
        case records
        case runtime
        case closing
    }

    package let previous: TabPresentation?
    package let current: TabPresentation?
    package let reason: Reason
    package let generation: UInt64

    package var left: [PresentedPane] {
        let kept = Set(current?.panes.map(\.id) ?? [])
        return previous?.panes.filter { !kept.contains($0.id) } ?? []
    }

    package var joined: [PresentedPane] {
        let known = Set(previous?.panes.map(\.id) ?? [])
        return current?.panes.filter { !known.contains($0.id) } ?? []
    }

    package var focusMoved: Bool { previous?.focusedContent != current?.focusedContent }
}
