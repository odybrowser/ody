import Foundation
import OdyDomain

@MainActor
package final class ClosedTabs {
    package static let limit = 10

    package let window: WindowID
    package var shownSpace: () -> SpaceID? = { nil }
    package var onReopen: (Reopened) -> Void = { _ in }
    private let stores: ContextStores
    private let undo: any UndoRegistering
    private var groups: [CloseGroup] = []

    package init(window: WindowID, stores: ContextStores, undo: any UndoRegistering) {
        self.window = window
        self.stores = stores
        self.undo = undo
    }

    package var canReopen: Bool { groups.contains { !$0.items.isEmpty } }

    package var openGroups: [CloseGroup] { groups }

    package func end() {
        groups.removeAll()
        undo.removeAll()
    }

    @discardableResult
    package func close(
        _ tabs: [TabID], in context: ContextID, named name: String, reason: ArchiveRecord.Reason = .manual,
        at date: Date = .now, focused: ContentID? = nil, handles: [ContentID: ClosedPageSessionID] = [:]
    ) throws(EditRejection) -> CloseGroup.ID {
        guard let store = stores.store(context) else { throw EditRejection(.targetUnavailable, "\(context)") }
        let closed = tabs.compactMap { store.records.closedTab($0) }
        try store.commit(.archive(tabs, reason, at: date))
        return push(context, name, closed.map(ClosedItem.tab), focused, handles)
    }

    @discardableResult
    package func close(
        _ content: ContentID, in context: ContextID, named name: String, reason: ArchiveRecord.Reason = .manual,
        at date: Date = .now, handle: ClosedPageSessionID? = nil
    ) throws(EditRejection) -> CloseGroup.ID {
        guard let store = stores.store(context) else { throw EditRejection(.targetUnavailable, "\(context)") }
        let closed = store.records.closedContent(content, detachedAs: .fresh())
        try store.commit(.archiveContent(content, reason, at: date))
        return push(context, name, closed.map { [.content($0)] } ?? [], content, handle.map { [content: $0] } ?? [:])
    }

    @discardableResult
    package func reopenLast() -> Reopened? {
        guard let index = groups.lastIndex(where: { !$0.items.isEmpty }) else { return nil }
        let item = groups[index].items.removeLast()
        let group = groups[index]
        if group.items.isEmpty {
            groups.remove(at: index)
            undo.remove(id: group.id)
        }
        return restore([item], of: group)
    }

    private func push(
        _ context: ContextID, _ name: String, _ items: [ClosedItem], _ focused: ContentID?,
        _ handles: [ContentID: ClosedPageSessionID]
    ) -> CloseGroup.ID {
        let group = CloseGroup(
            id: UUID(), context: context, name: name, focused: focused, items: items, handles: handles)
        groups.append(group)
        if groups.count > Self.limit { groups.removeFirst() }
        undo.register(name, id: group.id) { [weak self] in self?.undoClose(group.id) }
        return group.id
    }

    private func undoClose(_ id: CloseGroup.ID) {
        guard let index = groups.firstIndex(where: { $0.id == id }) else { return }
        let group = groups.remove(at: index)
        let reopened = restore(group.items, of: group)
        let items = group.items.filter { reopened.restored.contains($0.tab) }
        guard !items.isEmpty else { return }
        undo.register(group.name, id: UUID()) { [weak self] in self?.closeAgain(items, of: group) }
    }

    private func closeAgain(_ items: [ClosedItem], of group: CloseGroup) {
        guard let store = stores.store(group.context) else { return }
        if case .content(let closed) = items.first, let owner = store.owner(of: closed.content.id) {
            if store.tab(owner)?.isSplit == true {
                _ = try? close(closed.content.id, in: group.context, named: group.name)
            } else {
                _ = try? close([owner], in: group.context, named: group.name, focused: group.focused)
            }
            return
        }
        let tabs = items.map(\.tab).filter { store.tab($0) != nil }
        guard !tabs.isEmpty else { return }
        _ = try? close(tabs, in: group.context, named: group.name, focused: group.focused)
    }

    private func restore(_ items: [ClosedItem], of group: CloseGroup) -> Reopened {
        var reopened = Reopened(context: group.context)
        guard let store = stores.store(group.context) else { return reopened }
        var edits: [TabEdit] = []
        for item in items {
            let edit = item.reopening(fallback: fallback(for: item, in: store))
            if store.rejection(of: edits + [edit]) == nil {
                edits.append(edit)
                reopened.restored.append(item.tab)
                for content in item.contents { reopened.handles[content] = group.handles[content] }
            } else {
                let owners = item.contents.compactMap { store.owner(of: $0) }
                reopened.alreadyOpen += owners.filter { !reopened.alreadyOpen.contains($0) }
            }
        }
        if !reopened.restored.isEmpty, let change = try? store.commit(edits) {
            reopened.revision = change.revision
            reopened.focused = group.focused.flatMap { store.owner(of: $0) == nil ? nil : $0 }
        } else {
            reopened.restored = []
            reopened.handles = [:]
        }
        onReopen(reopened)
        return reopened
    }

    private func fallback(for item: ClosedItem, in store: TabStore) -> ContainerKey {
        store.ordinaryList(of: window, showing: shownSpace()) ?? item.root
    }
}
