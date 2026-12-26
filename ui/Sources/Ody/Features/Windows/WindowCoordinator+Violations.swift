import OdyDomain

extension WindowCoordinator {
    package var violations: [String] {
        var found: [String] = []
        var held: Set<PageID> = []
        for runtime in runtimes.values {
            for owner in runtime.owners.values {
                for (role, page) in owner.held {
                    let named = name(page.id, in: owner.context)
                    if !held.insert(page.id).inserted { found.append("\(named) is held twice") }
                    let binding = index.pages[page.id]
                    if binding?.window != runtime.id || binding?.context != owner.context || binding?.role != role {
                        found.append("\(named) is held outside its index entry")
                    }
                    if subscriptions[page.id] == nil { found.append("\(named) has no consumer") }
                }
            }
        }
        for (page, binding) in index.pages where !held.contains(page) {
            found.append("\(name(page, in: binding.context)) has no holder")
        }
        for (key, entry) in index.contents {
            if runtimes[entry.holder] == nil { found.append("\(name(key)) names a closed window") }
            if entry.phase == .creating, creations[key]?.generation != entry.generation {
                found.append("\(name(key)) awaits no creation")
            }
            if entry.phase != .creating, entry.page.flatMap({ index.pages[$0] }) == nil {
                found.append("\(name(key)) has no page")
            }
        }
        for key in creations.keys where index.contents[key]?.phase != .creating {
            found.append("creation of \(name(key)) has no reservation")
        }
        for record in closedWindows where runtimes[record.window] != nil {
            found.append("window \(record.window) is open and recorded as closed")
        }
        return found.sorted()
    }

    private func name(_ page: PageID, in context: ContextID) -> String {
        context.isPrivate ? "a private page" : "page \(page)"
    }

    private func name(_ key: ContentKey) -> String {
        key.context.isPrivate ? "private content" : "content \(key.content)"
    }
}
