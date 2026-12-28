import OdyIdentity

@MainActor
package protocol WindowHost<Engine>: AnyObject {
    associatedtype Engine: LiveEngine

    func runtimeChanged()
    func claim(for context: ContextID) -> Engine.BrowserClaim?
    func received(_ event: Engine.BrowserEvent, in context: ContextID)
    func wants(_ content: ContentID, in context: ContextID) -> Bool
    func presents(_ content: ContentID) -> Bool
    func lists(_ content: ContentID) -> Bool
    func created(_ page: Engine.Page, for content: ContentID, restored: Bool, requesters: [WindowID])
    func received(_ event: Engine.PageEvent, from page: Engine.Page, as role: PageRole)
    func willGive(_ page: Engine.Page, as role: PageRole)
    func took(_ page: Engine.Page, as role: PageRole, from source: WindowID)
    func arrived(_ page: Engine.Page, as role: PageRole, from source: WindowID) -> Bool
    func missed(_ page: Engine.Page, for content: ContentID)
    func stranded(_ page: Engine.Page)
    func kept(_ handle: ClosedPageSessionID, for content: ContentID, in context: ContextID)
    func membership() -> WindowMembership
}
