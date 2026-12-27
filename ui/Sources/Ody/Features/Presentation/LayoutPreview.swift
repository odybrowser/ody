import OdyDomain
import OdyIdentity

package struct LayoutPreview: Equatable, Sendable {
    package let tab: TabID
    package let proportions: [ContentID: Double]

    package init(tab: TabID, proportions: [ContentID: Double]) {
        self.tab = tab
        self.proportions = proportions
    }

    package func applies(to shown: PresentedTab) -> Bool {
        shown.id == tab && Set(proportions.keys) == Set(shown.contents)
    }

    package func layout(over committed: TabLayout) -> TabLayout {
        TabLayout(orientation: committed.orientation, proportions: proportions)
    }
}
