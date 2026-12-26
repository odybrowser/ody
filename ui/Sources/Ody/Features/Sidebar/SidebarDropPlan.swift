import Foundation
import OdyDomain

@MainActor
package struct SidebarDropPlan {
    package struct Steps: Equatable, Sendable {
        package var edits: [TabEdit] = []
        package var reversal: [TabEdit]?
        package var shows: ContentID?
        package var awaits: PendingPane?
    }

    package let store: TabStore
    package let window: WindowID
    package let shown: TabID?

    package init(store: TabStore, window: WindowID, shown: TabID?) {
        self.store = store
        self.window = window
        self.shown = shown
    }

    package func steps(for grab: SidebarGrab, at placement: DropPlacement) -> Steps? {
        guard let steps = draft(for: grab, at: placement), store.rejection(of: steps.edits) == nil else {
            return nil
        }
        return steps
    }

    package func joined(_ grab: SidebarGrab, onto target: TabID) -> [TabID] {
        let tabs = grab.items.compactMap(\.tab).filter { $0 != target && store.tab($0)?.isSplit == false }
        let room = Tab.contentLimit - (store.tab(target)?.contents.count ?? Tab.contentLimit)
        return Array(tabs.filter { store.canJoin($0, into: target) }.prefix(max(room, 0)))
    }

    package func accepts(linkAt placement: DropPlacement) -> Bool {
        switch placement {
        case .list(let list, _): parent(of: list).map(isOpen) ?? false
        case .into(let folder): isOpen(.folder(folder))
        case .join(let row, _):
            row.tab.flatMap(store.tab).map { $0.isSplit && $0.contents.count < Tab.contentLimit } ?? false
        case .favorites, .panes: false
        }
    }

    package func parent(of list: DropPlacement.List) -> ParentID? {
        switch list {
        case .pinned(let space): store.space(space) == nil ? nil : .container(.pinned(space))
        case .ordinary(let space): store.space(space) == nil ? nil : .container(.ordinary(space, window))
        case .folder(let folder): store.folder(folder) == nil ? nil : .folder(folder)
        }
    }

    private var reversals: SidebarReversals { SidebarReversals(store: store) }

    private func isOpen(_ parent: ParentID) -> Bool {
        parent.folder.flatMap(store.folder)?.isManaged != true && store.records.root(of: parent) != nil
    }

    private func draft(for grab: SidebarGrab, at placement: DropPlacement) -> Steps? {
        let items = store.records.topLevel(grab.items)
        guard !items.isEmpty else { return nil }
        switch placement {
        case .favorites(let space, let index):
            guard store.space(space)?.isShared == true, items.allSatisfy({ $0.tab != nil }) else { return nil }
            return Steps(edits: [.moveItems(items, to: .container(.favorites(space)), at: index)])
        case .list(let list, let index):
            guard let parent = parent(of: list) else { return nil }
            let before = store.items(in: parent).prefix(index).filter(items.contains).count
            return Steps(edits: [.moveItems(items, to: parent, at: index - before)])
        case .into(let folder):
            return Steps(edits: [.moveItems(items, to: .folder(folder), at: nil)])
        case .join(let row, let last):
            guard let target = row.tab else { return nil }
            let tabs = joined(grab, onto: target)
            guard let first = tabs.first else { return nil }
            return Steps(
                edits: tabs.enumerated().map { offset, tab in
                    .join(tab, into: target, at: last ? nil : offset, orientation: nil)
                }, reversal: reversals.parting(tabs) + reversals.layout(of: target),
                shows: store.tab(first)?.contents.first?.id)
        case .panes(let proposal):
            return panes(grab, proposal)
        }
    }

    private func panes(_ grab: SidebarGrab, _ proposal: PaneProposal) -> Steps? {
        guard grab.members.isEmpty, let lead = grab.lead.tab, let tab = store.tab(lead), !tab.isSplit,
            let content = tab.contents.first?.id
        else { return nil }
        guard let shown, let host = store.tab(shown) else { return Steps(shows: content) }
        if shown == lead {
            guard case .insert(let index) = proposal.target, store.placement(of: lead)?.window != nil else {
                return nil
            }
            return Steps(awaits: PendingPane(index: index > 0 ? 0 : 1, orientation: proposal.orientation))
        }
        switch proposal.target {
        case .insert(let index):
            return Steps(
                edits: [.join(lead, into: shown, at: index, orientation: proposal.orientation)],
                reversal: reversals.parting([lead]) + reversals.layout(of: shown), shows: content)
        case .replace(let index) where host.isSplit:
            guard host.contents.indices.contains(index) else { return nil }
            let parted = TabID(UUID())
            let orientation = host.layout?.orientation
            let back = TabEdit.join(parted, into: shown, at: index, orientation: orientation)
            return Steps(
                edits: [
                    .separate(host.contents[index].id, into: parted),
                    .join(lead, into: shown, at: index, orientation: orientation),
                ], reversal: reversals.parting([lead], rejoining: [back]) + reversals.layout(of: shown),
                shows: content)
        case .replace:
            return Steps(shows: content)
        }
    }
}
