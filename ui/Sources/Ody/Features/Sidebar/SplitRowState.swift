import OdyIdentity

package struct SplitRowState: Equatable, Sendable {
    package struct Pane: Equatable, Sendable, Identifiable {
        package let content: ContentID
        package let title: String

        package init(content: ContentID, title: String) {
            self.content = content
            self.title = title
        }

        package var id: ContentID { content }
    }

    package typealias Destination = SpaceDestination

    package var tab: TabID
    package var panes: [Pane]
    package var title: String?
    package var icon: String?
    package var isSelected = false
    package var isPinned = false
    package var isVertical = false
    package var canAddPane = true
    package var wantsRename = false
    package var destinations: [Destination] = []

    package init(tab: TabID, panes: [Pane]) {
        self.tab = tab
        self.panes = panes
    }

    package var name: String { title ?? "\(panes.count) Tabs" }

    package var isNamed: Bool { title != nil || icon != nil }
}
