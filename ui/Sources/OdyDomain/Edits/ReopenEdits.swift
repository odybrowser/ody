import OdyIdentity

extension ContextRecords {
    mutating func reopen(_ closed: ClosedTab, fallback: ContainerKey) throws(EditRejection) {
        guard tabs[closed.tab.id] == nil else { throw EditRejection(.identityInUse, "\(closed.tab.id)") }
        var tab = closed.tab
        for content in closed.tab.contents where tabByContent[content.id] != nil { tab.contents.remove(id: content.id) }
        guard !tab.contents.isEmpty else { throw EditRejection(.nothingToRestore, "\(tab.id)") }
        tab.settleLayout()
        var parent = closed.parent
        var index = closed.position(among: Array(items(in: parent)))
        if (try? checkPlacement(ofTabWithLiveLink: tab.liveLink != nil, into: parent)) == nil {
            parent = .container(fallback)
            index = 0
            tab.liveLink = nil
            try checkPlacement(ofTabWithLiveLink: false, into: parent)
        }
        for content in tab.contents { archive.remove(id: ArchiveEntryID(content.id.rawValue)) }
        store(tab)
        attach([.tab(tab.id)], to: parent, at: index)
    }

    mutating func reopen(
        _ closed: ClosedContent, fallback: ContainerKey, from window: WindowID?
    ) throws(EditRejection) {
        let content = closed.content
        guard tabByContent[content.id] == nil else { throw EditRejection(.nothingToRestore, "\(content.id)") }
        if var tab = tabs[closed.tab], tab.liveLink == nil, tab.contents.count < Tab.contentLimit,
            window.map({ isShown(.tab(closed.tab), in: $0) }) ?? true
        {
            tab.contents.insert(content, at: min(closed.index, tab.contents.count))
            var layout = tab.layout ?? TabLayout(orientation: closed.layout?.orientation ?? .horizontal)
            for (id, share) in closed.layout?.proportions ?? [:] where tab.layout == nil || id == content.id {
                layout.proportions[id] = share
            }
            tab.layout = layout
            tab.settleLayout()
            store(tab)
        } else {
            guard tabs[closed.detached] == nil else { throw EditRejection(.identityInUse, "\(closed.detached)") }
            try checkContainer(fallback)
            guard window == nil || fallback.window == window else { throw EditRejection(.scope, "\(fallback)") }
            store(Tab(id: closed.detached, contents: [content]))
            attach([.tab(closed.detached)], to: .container(fallback), at: 0)
        }
        archive.remove(id: ArchiveEntryID(content.id.rawValue))
    }
}

extension ClosedTab {
    package func position(among present: [ItemID]) -> Int {
        guard let old = siblings.firstIndex(of: .tab(tab.id)) else { return min(index, present.count) }
        for neighbour in siblings[..<old].reversed() {
            if let place = present.firstIndex(of: neighbour) { return place + 1 }
        }
        return 0
    }
}
