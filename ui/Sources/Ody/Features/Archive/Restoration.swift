import OdyDomain
import OdyIdentity

package struct Reclose: Equatable, Sendable {
    package let tab: TabID
    package let contents: [ContentID]
    package let pane: ContentID?
}

struct Restoration {
    var reopened: Reopened
    var settled: [ClosedItem] = []
    var recloses: [Reclose] = []
}

extension TabStore {
    func restore(
        _ items: [ClosedItem], of group: CloseGroup, from window: WindowID, fallback: (ClosedItem) -> ContainerKey
    ) -> Restoration {
        var result = Restoration(reopened: Reopened(context: context))
        var edits: [TabEdit] = []
        var accepted: [(item: ClosedItem, closed: [ContentID])] = []
        for item in items {
            let edit = item.reopening(fallback: fallback(item), from: window)
            switch rejection(of: edits + [edit])?.reason {
            case nil:
                edits.append(edit)
                accepted.append((item, item.contents.filter { owner(of: $0) == nil }))
            case .nothingToRestore, .identityInUse: result.settled.append(item)
            default: result.reopened.kept.append(item.tab)
            }
            for open in item.contents.compactMap({ owner(of: $0) })
            where !result.reopened.alreadyOpen.contains(open) {
                result.reopened.alreadyOpen.append(open)
            }
        }
        guard !edits.isEmpty, let change = try? commit(edits) else {
            result.reopened.kept += accepted.map(\.item.tab)
            return result
        }
        result.reopened.revision = change.revision
        for (item, closed) in accepted {
            let back = closed.filter { change.changes.contents.contains($0) }
            result.settled.append(item)
            guard let owner = back.first.flatMap({ owner(of: $0) }), let tab = tab(owner) else { continue }
            result.reopened.contents += back
            if !result.reopened.restored.contains(owner) { result.reopened.restored.append(owner) }
            for content in back { result.reopened.handles[content] = group.handles[content] }
            let pane = tab.contents.count > back.count ? back.first : nil
            result.recloses.append(Reclose(tab: owner, contents: tab.contents.ids.elements, pane: pane))
        }
        result.reopened.focused = group.focused.flatMap { result.reopened.contents.contains($0) ? $0 : nil }
        return result
    }
}
