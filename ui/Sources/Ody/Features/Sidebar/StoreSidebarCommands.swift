import Foundation
import OdyDomain

@MainActor
package final class StoreSidebarCommands: SidebarCommands {
    private let window: WindowID
    private let stores: ContextStores
    private struct Step {
        let context: ContextID
        let edits: [TabEdit]
        let reversal: [TabEdit]
    }

    private var done: [Step] = []
    private var undone: [Step] = []
    package var shownSpace: () -> SpaceID? = { nil }
    package var shownTab: () -> TabID? = { nil }
    package var show: (ContentID) -> Void = { _ in }
    package var awaitPane: (PendingPane) -> Void = { _ in }
    package var fallback: (SidebarCommand) -> Void = { _ in }

    package var history: (undo: Int, redo: Int) { (done.count, undone.count) }

    package init(window: WindowID, stores: ContextStores) {
        self.window = window
        self.stores = stores
    }

    package func plan(in space: SpaceID?) -> SidebarDropPlan? {
        guard let space, let store = stores.store(owning: space) else { return nil }
        return SidebarDropPlan(store: store, window: window, shown: shownTab())
    }

    package func drop(_ grab: SidebarGrab, at placement: DropPlacement) -> Bool {
        guard let plan = plan(in: shownSpace()), let steps = plan.steps(for: grab, at: placement),
            commit(steps.edits, in: plan.store, reversal: steps.reversal)
        else { return false }
        steps.shows.map(show)
        steps.awaits.map(awaitPane)
        return true
    }

    package func open(_ link: URL, at placement: DropPlacement) -> Bool { false }

    package func perform(_ command: SidebarCommand) {
        guard let store = shownSpace().flatMap(stores.store(owning:)) else { return fallback(command) }
        let reversals = SidebarReversals(store: store)
        switch command {
        case .undo:
            guard let step = done.popLast(), let change = replay(step.reversal, in: step.context) else { return }
            undone.append(Step(context: step.context, edits: change.inverse ?? step.edits, reversal: step.reversal))
        case .redo:
            guard let step = undone.popLast(), let change = replay(step.edits, in: step.context) else { return }
            done.append(Step(context: step.context, edits: step.edits, reversal: change.inverse ?? step.reversal))
        case .renameFolder(let folder, let title): commit([.renameFolder(folder, to: title)], in: store)
        case .setFolderIcon(let folder, let icon): commit([.setFolderIcon(folder, to: icon)], in: store)
        case .deleteFolders(let folders):
            guard let reversal = reversals.planting(folders) else { return fallback(command) }
            commit([.removeItems(folders.map(ItemID.folder))], in: store, reversal: reversal)
        case .newNestedFolder(let folder):
            commit([.insertFolder(Folder(id: FolderID(UUID())), into: .folder(folder), at: 0)], in: store)
        case .wrapInFolder(let items): wrap(items, in: store)
        case .renameSplit(let tab, let title): commit([.renameTab(tab, to: title)], in: store)
        case .setSplitIcon(let tab, let icon): commit([.setTabIcon(tab, to: icon)], in: store)
        case .separate(let content):
            let tab = TabID(UUID())
            commit([.separate(content, into: tab)], in: store, reversal: reversals.rejoining(content, from: tab))
        default: fallback(command)
        }
    }

    private func wrap(_ items: [ItemID], in store: TabStore) {
        let top = store.records.topLevel(items)
        guard let first = top.first, let parent = store.records.parent(of: first),
            let index = store.items(in: parent).firstIndex(of: first)
        else { return }
        let folder = FolderID(UUID())
        commit(
            [.insertFolder(Folder(id: folder), into: parent, at: index), .moveItems(top, to: .folder(folder), at: 0)],
            in: store)
    }

    @discardableResult
    private func commit(_ edits: [TabEdit], in store: TabStore, reversal: [TabEdit]? = nil) -> Bool {
        guard let change = try? store.commit(edits) else { return false }
        guard !change.changes.isEmpty else { return true }
        if let reversal = change.inverse ?? reversal {
            done.append(Step(context: store.context, edits: edits, reversal: reversal))
        }
        undone = []
        return true
    }

    private func replay(_ edits: [TabEdit], in context: ContextID) -> TabStoreChange? {
        stores.store(context).flatMap { try? $0.commit(edits) }
    }
}
