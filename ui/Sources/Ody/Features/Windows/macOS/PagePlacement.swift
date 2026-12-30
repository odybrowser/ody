import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class PagePlacement {
    var peeksFromKeptTabs: () -> Bool = { true }
    var toast: (ToastMessage, Toast.Location) -> Void = { _, _ in }
    var announce: (ContentID, PageID?) -> Void = { _, _ in }
    private let records: WindowRecords
    private let selection: WindowSelection
    private let pages: WindowPages
    private let switching: TabSwitching
    private let opening: TabOpening
    private let splits: SplitEditing
    private let peeks: WindowPeeks
    private let policy: LinkPolicy
    private let front: WindowFront
    private let others: OtherWindows

    init(
        records: WindowRecords, selection: WindowSelection, pages: WindowPages, switching: TabSwitching,
        opening: TabOpening, splits: SplitEditing, peeks: WindowPeeks, policy: LinkPolicy, front: WindowFront,
        others: OtherWindows
    ) {
        self.records = records
        self.selection = selection
        self.pages = pages
        self.switching = switching
        self.opening = opening
        self.splits = splits
        self.peeks = peeks
        self.policy = policy
        self.front = front
        self.others = others
    }

    func place(
        _ page: any Page, url: URL?, disposition asked: OpenDisposition, byPage: Bool, from opener: ContentID,
        insidePeek: Bool
    ) {
        let held = NSEvent.modifierFlags.intersection([.option, .command, .shift, .control])
        if records.kind == .little, asked == .backgroundTab || asked == .splitView {
            page.drop()
            if let url { front.page?.load(url) }
            return
        }
        let disposition = asked == .backgroundTab && held.contains(.option) ? .splitView : asked
        let source = insidePeek ? peeks.page(over: opener) : pages.contents[opener]
        let inSight = source.map { front.isInSight($0.id) } ?? true
        let inWindow = disposition == .newWindow && (!byPage || insidePeek || !policy.allowsShiftClickToPeek)
        if inWindow, insidePeek || records.kind != .regular {
            page.drop()
            if let url { others.open(url) }
            return
        }
        guard records.content(opener) != nil else {
            guard insidePeek, PeekAnchor(opener.rawValue) == peeks.archived,
                let content = opening.insert(opening.make(url: url), atTopOf: selection.shownSpace)
            else { return page.drop() }
            pages.install(page, for: content)
            if inWindow { others.tearOff(content) } else if inSight { switching.select(content) }
            return
        }
        guard let space = records.space(of: opener) else { return page.drop() }
        let background = disposition == .backgroundTab
        let behind = background || !inSight
        let announcer = inSight ? source.map { PageID($0.id) } : nil
        let asksSplit = disposition == .splitView
        let fromKept = !background && !asksSplit && records.keepsAddress(opener)
        let routed =
            insidePeek || inWindow || asksSplit
            ? nil
            : url.flatMap { policy.route(for: $0, from: opener, inSight: inSight) }
                .flatMap { $0.inOwnContext ? $0.space : nil }
        let peeksFromKept = fromKept && peeksFromKeptTabs() && !(disposition == .popup && routed != nil)
        if !insidePeek, !inWindow, disposition == .newWindow || peeksFromKept {
            peeks.present(page, from: opener)
            return
        }
        let tab = opening.make(url: url, opener: opener)
        guard let content = tab.contents.ids.first else { return page.drop() }
        if let routed {
            guard opening.insert(tab, atTopOf: routed) != nil else { return page.drop() }
            pages.install(page, for: content)
            return behind ? announce(content, announcer) : switching.reveal(content)
        }
        let split = asksSplit && space == selection.shownSpace
        let full = split && records.presented(with: opener).count >= Tab.contentLimit
        guard opening.insert(tab, after: opener, in: space) != nil else { return page.drop() }
        var moved = false
        if split, !full {
            splits.join([content], beside: opener, taking: [opener])
            moved = move(content, toSpaceRoutedFor: url, from: opener)
        }
        pages.install(page, for: content)
        if full { return toast(.splitViewFull, .window) }
        if moved, inSight { return switching.reveal(content) }
        guard records.isSelectable(content, in: selection.shownSpace) else { return }
        if behind { announce(content, announcer) }
        if inWindow { others.tearOff(content) } else if !behind { switching.select(content) }
    }

    func place(_ page: any Page, isActive: Bool, in context: ContextID) {
        let shown = selection.shownSpace
        let space =
            records.context(of: shown) == context
            ? shown : records.spaces.first { records.context(of: $0) == context }
        guard let space, let content = opening.insert(opening.make(url: page.url), atTopOf: space) else {
            return page.drop()
        }
        pages.install(page, for: content)
        if isActive { switching.reveal(content) }
    }

    private func move(_ content: ContentID, toSpaceRoutedFor url: URL?, from opener: ContentID) -> Bool {
        guard let url, policy.navigation(for: opener, to: url) == .newPage,
            let route = policy.route(for: url, from: opener), route.inOwnContext,
            let store = records.store(owning: route.space), let host = store.owner(of: content),
            let list = records.ordinaryList(in: route.space)
        else { return false }
        let pinned = store.placement(of: host)?.keepsAddress == true
        let target = ParentID.container(pinned ? .pinned(route.space) : list)
        return (try? store.commit(.moveItems([.tab(host)], to: target, at: pinned ? nil : 0))) != nil
    }
}
