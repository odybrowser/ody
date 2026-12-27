import OdyIdentity

package struct PaneRegistry: Sendable {
    private var panes: [ContentID: PaneID] = [:]

    package init() {}

    package mutating func pane(for content: ContentID) -> PaneID {
        if let known = panes[content] { return known }
        let made = PaneID.fresh()
        panes[content] = made
        return made
    }

    package func known(_ content: ContentID) -> PaneID? { panes[content] }

    package mutating func keep(where survives: (ContentID) -> Bool) {
        panes = panes.filter { survives($0.key) }
    }
}
