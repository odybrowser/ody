import OdyDomain
import OdyIdentity

extension ClosedTabs {
    package func record(
        _ result: ClosingResult, in context: ContextID, named name: String, focused: ContentID? = nil
    ) throws(EditRejection) {
        guard let store = stores.store(context) else { throw EditRejection(.targetUnavailable, "\(context)") }
        let closed = Set(result.closedContents)
        var tabs: [TabID] = []
        var panes: [ContentID] = []
        for content in result.closedContents {
            guard let tab = store.owner(of: content), let contents = store.tab(tab)?.contents.ids else { continue }
            if !closed.isSuperset(of: contents) {
                panes.append(content)
            } else if !tabs.contains(tab) {
                tabs.append(tab)
            }
        }
        if !tabs.isEmpty {
            try close(
                tabs, in: context, named: name, focused: focused.flatMap { closed.contains($0) ? $0 : nil },
                handles: result.handles.filter { !panes.contains($0.key) })
        }
        for content in panes { try close(content, in: context, named: name, handle: result.handles[content]) }
    }
}
