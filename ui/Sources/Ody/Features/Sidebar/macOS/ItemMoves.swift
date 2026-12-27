import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class ItemMoves {
    var toast: (ToastMessage, Toast.Location) -> Void = { _, _ in }
    var endToast: (ToastMessage) -> Void = { _ in }
    private var pending = 0
    var window: () -> NSWindow? = { nil }
    var closeWindow: () -> Void = {}
    let records: WindowRecords
    let selection: WindowSelection
    let pages: WindowPages
    let switching: TabSwitching
    let picks: SidebarPicks
    let undo: any UndoRegistering
    let transfers: TabTransfers
    let others: OtherWindows

    init(
        records: WindowRecords, selection: WindowSelection, pages: WindowPages, switching: TabSwitching,
        picks: SidebarPicks, undo: any UndoRegistering, transfers: TabTransfers, others: OtherWindows
    ) {
        self.records = records
        self.selection = selection
        self.pages = pages
        self.switching = switching
        self.picks = picks
        self.undo = undo
        self.transfers = transfers
        self.others = others
    }

    private var isStandalone: Bool { records.kind == .standalone || records.kind == .little }

    func target(_ space: SpaceID) -> TabStore? {
        records.stores.directory.references.first { $0.space == space }.flatMap { records.stores.store($0.context) }
    }

    func canMove(_ item: ItemID, to space: SpaceID) -> Bool {
        guard let source = records.store(holding: item), let root = source.records.root(of: item),
            root.space != space, let target = target(space)
        else { return false }
        return target.context == source.context || item.folder == nil
    }

    func move(_ asked: [ItemID], to space: SpaceID, closingWindow: Bool = false) {
        let items = asked.filter { canMove($0, to: space) }
        guard let first = items.first, let source = records.store(holding: first), let target = target(space),
            let name = target.space(space)?.name, !records.kind.isPrivate,
            let destination = isStandalone ? others.regular(space) : others.own()
        else { return }
        let tabs = tabs(under: items, in: source)
        guard target.context != source.context else {
            return carry(items, in: source, to: space, of: destination, closingWindow: closingWindow)
        }
        if isStandalone { destination.bringToFront() }
        let closing = closingWindow || records.kind == .little
        ProfilePrompts.confirmMove(tabCount: tabs.count, to: name, on: destination.window) { [weak self] in
            self?.transfer(
                tabs, from: source, to: .ordinary(space, destination.id), of: destination, closingWindow: closing)
        }
    }

    func moveAllToRegularWindow(into space: SpaceID) {
        guard let own = records.ownSpace, let list = records.ordinaryList(in: own),
            let store = records.store(owning: own)
        else { return }
        move(store.items(in: .container(list)), to: space, closingWindow: true)
    }

    func moveFavorite(_ content: ContentID, to profile: ProfileID) {
        guard records.isFavorite(content), let source = records.store(holding: content),
            source.context.profile != profile, let tab = source.owner(of: content),
            let reference = records.stores.directory.references.first(where: { $0.context.profile == profile }),
            let destination = others.regular(reference.space)
        else { return }
        let name = records.stores.store(reference.context)?.space(reference.space)?.name ?? ""
        ProfilePrompts.confirmMove(tabCount: 1, to: name, on: window()) { [weak self] in
            self?.transfer([tab], from: source, to: .favorites(reference.space), of: destination)
        }
    }

    func transfer(
        _ tabs: [TabID], from source: TabStore, to container: ContainerKey, of destination: WindowScope,
        closingWindow: Bool = false
    ) {
        let focused = selection.current.flatMap { current in
            tabs.contains { source.tab($0)?.contents[id: current] != nil } ? current : nil
        }
        guard let target = target(container.space)?.context else { return }
        picks.clear()
        Task { [transfers, weak self, weak destination] in
            var arrived: [ContentID: ContentID] = [:]
            var moved = 0
            var interrupted: [MoveID] = []
            for tab in tabs.reversed() {
                let kept = container.window != nil && source.placement(of: tab).map { $0.window == nil } == true
                let request = TransferRequest(
                    tab: tab, source: source.context, destination: target,
                    container: kept ? .pinned(container.space) : container, index: kept ? nil : 0)
                let plan: TransferPlan
                do {
                    plan = try await transfers.transfer(request)
                } catch TransferFailure.interrupted(let move) {
                    guard let waiting = transfers.plans[move] else { continue }
                    interrupted.append(move)
                    plan = waiting
                } catch {
                    continue
                }
                moved += 1
                for (old, new) in zip(plan.original.tab.contents.ids, plan.recreated.contents.ids) {
                    arrived[old] = new
                }
            }
            if !interrupted.isEmpty {
                self?.showPending(interrupted.count)
                await transfers.settled(interrupted)
                self?.showPending(-interrupted.count)
            }
            if let destination, let content = focused.flatMap({ arrived[$0] }) {
                destination.switching.selectSpace(container.space)
                destination.switching.select(content)
            }
            if closingWindow, moved == tabs.count { self?.closeWindow() }
        }
    }

    private func showPending(_ change: Int) {
        endToast(.movePending(count: pending))
        pending += change
        if pending > 0 { toast(.movePending(count: pending), .window) }
    }

    private func tabs(under items: [ItemID], in store: TabStore) -> [TabID] {
        store.records.topLevel(items).flatMap { item in
            switch item {
            case .tab(let tab): [tab]
            case .folder(let folder): store.records.tabs(under: .folder(folder))
            }
        }
    }

    private func carry(
        _ asked: [ItemID], in store: TabStore, to space: SpaceID, of destination: WindowScope, closingWindow: Bool
    ) {
        let items = store.records.topLevel(asked)
        let contents = tabs(under: items, in: store).flatMap { store.tab($0)?.contents.ids.elements ?? [] }
        let focused = selection.presented.contains(where: contents.contains) ? selection.current : nil
        let from = selection.shownSpace
        let places = items.compactMap { item in
            store.records.parent(of: item).flatMap { parent in
                store.items(in: parent).firstIndex(of: item).map { ItemPlace(item: item, parent: parent, index: $0) }
            }
        }
        let pinned = items.filter { item in
            if item.folder != nil { return true }
            if case .pinned = store.records.root(of: item) { return true }
            return false
        }
        let ordinary = items.filter { !pinned.contains($0) }
        var edits: [TabEdit] = []
        if !pinned.isEmpty { edits.append(.moveItems(pinned, to: .container(.pinned(space)), at: nil)) }
        if !ordinary.isEmpty {
            edits.append(.moveItems(ordinary, to: .container(.ordinary(space, destination.id)), at: 0))
        }
        picks.clear()
        if isStandalone {
            for content in contents {
                if records.kind == .little { pages.live(content)?.devTools.closeIfUndocked() }
                guard let key = records.key(of: content) else { continue }
                pages.runtime.ensure(key, for: destination.id, keepingFrame: false)
            }
        }
        guard (try? store.commit(edits)) != nil else { return }
        if !isStandalone {
            undo.register(places.count == 1 ? UndoStrings.moveItem : UndoStrings.moveItems, id: UUID()) {
                _ = try? store.commit(.restoreItems(places))
            }
        }
        if let focused {
            selection.choose(nil, in: from)
            destination.switching.selectSpace(space)
            destination.switching.select(focused)
        } else if !isStandalone, items.count > 1, let first = contents.first {
            toast(.itemsMoved(first.rawValue), .window)
        }
        guard isStandalone else { return }
        destination.bringToFront()
        if closingWindow || records.kind == .little { Task { [weak self] in self?.closeWindow() } }
    }
}
