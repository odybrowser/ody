import Foundation
import OdyDomain
import OdyIdentity

extension TabClosing {
    func finished(
        _ result: ClosingResult, in context: ContextID, named name: String?, focused: ContentID?, grouped: Bool
    ) {
        let ending = result.closedContents.filter { records.content($0) != nil }
        guard !ending.isEmpty, let store = records.stores.store(context) else { return }
        let single = grouped ? nil : ending.first
        let space = single.flatMap(records.space(of:))
        let wasSelected = single != nil && space.flatMap { selection.chosen[$0] } == single
        let referrer = single.flatMap { selection.referrers.removeValue(forKey: $0) }
        var next: ContentID?
        if wasSelected, let single, let space {
            let favorite = records.isFavorite(single)
            next =
                referrer.flatMap { records.isSelectable($0, in: space) ? $0 : nil }
                ?? switching.next(closing: single, deselecting: favorite, in: space, alsoClosing: Set(ending))
        }
        let closesWindow = records.ownSpace.map { Set(records.contents(in: $0)) == Set(ending) } ?? false
        hideLiveLinks(of: ending, in: store)
        if closesWindow, records.kind == .standalone {
            let tabs = Set(ending.compactMap(store.owner(of:))).map(ItemID.tab)
            _ = try? store.commit(.removeItems(tabs))
        } else if let name {
            if (try? closed.record(result, in: context, named: name, focused: focused)) != nil {
                stack.append(contentsOf: Array(repeating: .tabs, count: ending.count))
            }
        } else if let single, let tab = store.records.owner(of: single) {
            _ = try? store.commit(
                tab.isSplit ? .archiveContent(single, .manual, at: .now) : .archive([tab.id], .manual, at: .now))
        }
        for content in ending where records.content(content) == nil {
            pages.dropEverywhere(content)
            ended(content)
        }
        if wasSelected, let space { switching.show(next, after: nil, in: space) }
        if wasSelected, let referrer, referrer != next { switching.reveal(referrer) }
        if closesWindow { closeWindow() }
    }

    private func hideLiveLinks(of contents: [ContentID], in store: TabStore) {
        var edits: [TabEdit] = []
        var hidden: [FolderID: ManagedFolderChoices] = [:]
        for content in contents {
            guard let tab = store.records.owner(of: content), let link = tab.liveLink,
                case .folder(let folder) = store.records.parent(of: .tab(tab.id)),
                let record = store.folder(folder), record.isManaged
            else { continue }
            var choices = hidden[folder] ?? record.choices ?? ManagedFolderChoices()
            choices.hiddenLinks.insert(link)
            hidden[folder] = choices
        }
        for (folder, choices) in hidden { edits.append(.setFolderChoices(folder, to: choices)) }
        if !edits.isEmpty { _ = try? store.commit(edits) }
    }
}
