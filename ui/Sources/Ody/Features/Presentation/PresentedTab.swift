import OdyDomain
import OdyIdentity

package struct PresentedTab: Equatable, Sendable {
    package let id: TabID
    package let context: ContextID
    package let contents: [ContentID]
    package let layout: TabLayout?

    package init(id: TabID, context: ContextID, contents: [ContentID], layout: TabLayout?) {
        self.id = id
        self.context = context
        self.contents = contents
        self.layout = layout
    }

    package init(_ tab: Tab, in context: ContextID) {
        self.init(id: tab.id, context: context, contents: tab.contents.ids.elements, layout: tab.layout)
    }

    package var committed: TabLayout { layout ?? TabLayout() }
}
