import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class ClosedTabs {
    package static let limit = 10

    package let window: WindowID
    package var shownSpace: () -> SpaceID? = { nil }
    package var onReopen: (Reopened) -> Void = { _ in }
    package var pushed: (CloseGroup.ID) -> Void = { _ in }
    package var reclose: Reclosing = { _, _, _ in [:] }
    package var stage: ([ContentID: ClosedPageSessionID], ContextID) -> Void = { _, _ in }
    let stores: ContextStores
    private let undo: any UndoRegistering
    var groups: [CloseGroup] = []

    package init(window: WindowID, stores: ContextStores, undo: any UndoRegistering) {
        self.window = window
        self.stores = stores
        self.undo = undo
    }

    package var canReopen: Bool { groups.contains { !$0.items.isEmpty } }

    package func end() {
        groups.removeAll()
        undo.removeAll()
    }

    @discardableResult
    package func close(
        _ tabs: [TabID], in context: ContextID, named name: String, reason: ArchiveRecord.Reason = .manual,
        at date: Date = .now, focused: ContentID? = nil, handles: [ContentID: ClosedPageSessionID] = [:],
        expecting: [Expectation] = [], as id: CloseGroup.ID = UUID()
    ) throws(EditRejection) -> CloseGroup.ID {
        let store = try store(context, showing: tabs)
        let closed = tabs.compactMap { store.records.closedTab($0) }
        try store.commit([.expect(expecting), .archive(tabs, reason, at: date)])
        return push(id, context, name, closed.map(ClosedItem.tab), focused, handles)
    }

    @discardableResult
    package func close(
        _ content: ContentID, in context: ContextID, named name: String, reason: ArchiveRecord.Reason = .manual,
        at date: Date = .now, handle: ClosedPageSessionID? = nil, expecting: [Expectation] = [],
        as id: CloseGroup.ID = UUID()
    ) throws(EditRejection) -> CloseGroup.ID {
        let owner = stores.store(context)?.owner(of: content)
        let store = try store(context, showing: owner.map { [$0] } ?? [])
        let closed = store.records.closedContent(content, detachedAs: .fresh())
        try store.commit([.expect(expecting), .archiveContent(content, reason, at: date)])
        let handles = handle.map { [content: $0] } ?? [:]
        return push(id, context, name, closed.map { [.content($0)] } ?? [], content, handles)
    }

    package func holds(_ id: CloseGroup.ID) -> Bool { groups.contains { $0.id == id && !$0.items.isEmpty } }

    @discardableResult
    package func reopenLast(in id: CloseGroup.ID? = nil) -> Reopened? {
        guard let group = groups.last(where: { !$0.items.isEmpty && (id == nil || $0.id == id) }),
            let item = group.items.last
        else { return nil }
        return settle(restore([item], of: group), in: group.id).reopened
    }

    func store(_ context: ContextID, showing tabs: [TabID]) throws(EditRejection) -> TabStore {
        guard let store = stores.store(context) else { throw EditRejection(.targetUnavailable, "\(context)") }
        for tab in tabs {
            guard store.tab(tab) != nil else { throw EditRejection(.unknownRecord, "\(tab)") }
            guard store.records.isShown(.tab(tab), in: window) else { throw EditRejection(.scope, "\(tab)") }
        }
        return store
    }

    private func push(
        _ id: CloseGroup.ID, _ context: ContextID, _ name: String, _ items: [ClosedItem], _ focused: ContentID?,
        _ handles: [ContentID: ClosedPageSessionID]
    ) -> CloseGroup.ID {
        let group = CloseGroup(id: id, context: context, name: name, focused: focused, items: items, handles: handles)
        groups.append(group)
        if groups.count > Self.limit { groups.removeFirst() }
        undo.register(name, id: group.id) { [weak self] in self?.undoClose(group.id) }
        pushed(group.id)
        return group.id
    }

    private func undoClose(_ id: CloseGroup.ID) {
        guard let group = groups.first(where: { $0.id == id }) else { return }
        let recloses = group.recloses + settle(restore(group.items, of: group), in: id).recloses
        if let index = groups.firstIndex(where: { $0.id == id }) {
            groups[index].recloses = recloses
            undo.keep(group.name, id: id) { [weak self] in self?.undoClose(id) }
        } else if !recloses.isEmpty {
            undo.register(group.name, id: UUID()) { [weak self] in self?.closeAgain(recloses, of: group) }
        }
    }

    private func restore(_ items: [ClosedItem], of group: CloseGroup) -> Restoration {
        guard let store = stores.store(group.context) else {
            return Restoration(reopened: Reopened(context: group.context), settled: items)
        }
        return store.restore(items, of: group, from: window) { self.destination(for: $0, in: store) }
    }

    private func settle(_ restoration: Restoration, in id: CloseGroup.ID) -> Restoration {
        if let index = groups.firstIndex(where: { $0.id == id }) {
            groups[index].items.removeAll { restoration.settled.contains($0) }
            for content in restoration.reopened.contents { groups[index].handles[content] = nil }
            if groups[index].items.isEmpty {
                groups.remove(at: index)
                undo.remove(id: id)
            }
        }
        onReopen(restoration.reopened)
        return restoration
    }

    private func destination(for item: ClosedItem, in store: TabStore) -> ContainerKey {
        let first = stores.directory.references.first { $0.context == store.context }?.space
        let spaces = [shownSpace(), item.root.space, first]
        return spaces.lazy.compactMap { store.ordinaryList(of: self.window, showing: $0) }.first ?? item.root
    }
}
