import OdyDomain
import OdyIdentity

@MainActor
package protocol PresentationSource: AnyObject {
    func tab(_ id: TabID) -> PresentedTab?
    func tab(showing content: ContentID) -> PresentedTab?
    func availability(of content: ContentID, in context: ContextID) -> PaneAvailability
    func commit(_ layout: TabLayout, of tab: PresentedTab) -> Bool
}
