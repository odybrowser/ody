import Foundation
import ODK
import OdyApplication
import OdyDomain

@MainActor
final class TabClosing {
    enum Reopenable {
        case tabs
        case peek
    }

    var toast: (ToastMessage) -> Void = { _ in }
    var closeWindow: () -> Void = {}
    var reopenWindow: () -> Void = {}
    var canReopenWindow: () -> Bool = { false }
    var isLeaving: (ContentID) -> Bool = { _ in false }
    var cancelsSignIn: (ContentID) -> Bool = { _ in false }
    var reopenPeek: () -> Bool = { false }
    var ended: (ContentID) -> Void = { _ in }
    var unhide: (URL, FolderID) -> Void = { _, _ in }
    var stack: [Reopenable] = []
    let records: WindowRecords
    let selection: WindowSelection
    let state: WindowState
    let pages: WindowPages
    let switching: TabSwitching
    let closed: ClosedTabs
    let undo: any UndoRegistering
    private let windows: OpenWindows

    init(
        records: WindowRecords, selection: WindowSelection, state: WindowState, pages: WindowPages,
        switching: TabSwitching, closed: ClosedTabs, undo: any UndoRegistering, windows: OpenWindows
    ) {
        self.records = records
        self.selection = selection
        self.state = state
        self.pages = pages
        self.switching = switching
        self.closed = closed
        self.undo = undo
        self.windows = windows
        closed.shownSpace = { [selection] in selection.shownSpace }
        closed.onReopen = { [weak self] in self?.reopened($0) }
    }

    var canReopen: Bool {
        records.kind != .little
            && (selection.reopenable != nil || closed.canReopen || stack.contains(.peek) || canReopenWindow())
    }

    func close(_ content: ContentID) {
        if cancelsSignIn(content) { return }
        if records.isFavorite(content) {
            if let record = records.content(content), let url = record.address, let page = pages.contents[content],
                !record.isAt(page.url)
            {
                page.load(url)
            }
            return switching.deselect(content)
        }
        guard !records.isPinned(content) else { return rest(content) }
        archive([content], named: UndoStrings.archiveTab)
    }

    func archivePinned(_ content: ContentID) {
        guard records.isPinned(content) else { return close(content) }
        archive([content], named: UndoStrings.archiveTab)
    }

    func removeFavorite(_ content: ContentID) {
        guard records.isFavorite(content) else { return }
        archive([content], named: UndoStrings.archiveTab)
    }

    func keepsRowWhenClosedFromSwitcher(_ content: ContentID) -> Bool {
        records.keepsAddress(content) && !records.isInSplit(content)
    }

    func closeSwitcherItem(_ content: ContentID) {
        guard keepsRowWhenClosedFromSwitcher(content) else { return close(content) }
        if !pages.leave(content) { dropEverywhere(content) }
        selection.deselected.insert(content)
        for (space, selected) in selection.chosen where selected == content {
            switching.show(nil, after: content, in: space)
        }
    }

    func reopenLast() {
        if let content = selection.reopenable {
            selection.reopenable = nil
            return switching.reveal(content)
        }
        guard records.kind != .little else { return }
        while let last = stack.popLast() {
            switch last {
            case .peek: if reopenPeek() { return }
            case .tabs: if closed.reopenLast() != nil { return }
            }
        }
        if closed.reopenLast() == nil { reopenWindow() }
    }

    func pageEnded(_ content: ContentID, session: PageSessionID?) {
        guard let key = records.key(of: content) else { return }
        let requested = pages.contents[content].map { pages.runtime.settlesClose(of: PageID($0.id)) } ?? false
        pages.release(content)
        guard !requested, !isLeaving(content) else { return }
        guard !records.keepsAddress(content) else {
            for peer in windows.all { peer.pages.placeholders[content] = nil }
            return records.isFavorite(content) ? switching.deselect(content) : rested(content)
        }
        let handle = session.map { ClosedPageSessionID(rawValue: $0.rawValue) }
        let result = ClosingResult(
            group: UUID(), closed: [.content(content)], handles: handle.map { [content: $0] } ?? [:])
        finished(result, in: key.context, named: UndoStrings.archiveTab, focused: nil, grouped: false)
    }

    func archive(
        _ contents: [ContentID], named name: String, focused: ContentID? = nil, grouped: Bool = false,
        announcing: Bool = false, then after: @escaping (ClosingResult) -> Void = { _ in }
    ) {
        let keyed = contents.compactMap { content in records.key(of: content) }
        for (context, keys) in Dictionary(grouping: keyed, by: \.context) {
            let ordered = contents.filter { content in keys.contains { $0.content == content } }
            pages.runtime.close(ordered, in: context) { [weak self] result in
                self?.undo.grouped {
                    self?.finished(result, in: context, named: name, focused: focused, grouped: grouped)
                    after(result)
                }
                if announcing, !result.closedContents.isEmpty { self?.toast(.undo("Cleared Tabs")) }
            }
        }
    }

    private func rest(_ content: ContentID) {
        if !pages.leave(content) { dropEverywhere(content) }
        rested(content)
    }

    private func rested(_ content: ContentID) {
        guard let space = records.space(of: content) else { return }
        for peer in windows.all { peer.state.forgetCreation(of: content) }
        let wasSelected = selection.chosen[space] == content
        let next = wasSelected ? switching.next(closing: content, deselecting: true, in: space) : nil
        selection.deselected.insert(content)
        if wasSelected, space == selection.shownSpace { selection.reopenable = content }
        if wasSelected { switching.show(next, after: content, in: space) }
    }

    func dropEverywhere(_ content: ContentID) {
        for peer in windows.all { peer.pages.drop([content]) }
    }

    private func reopened(_ reopened: Reopened) {
        for content in reopened.contents {
            state.created(content)
            guard let tab = records.tab(holding: content), let link = tab.liveLink,
                case .folder(let folder) = records.store(holding: content)?.records.parent(of: .tab(tab.id))
            else { continue }
            unhide(link, folder)
        }
        guard let focused = reopened.focused ?? reopened.contents.first, let space = records.space(of: focused)
        else { return }
        switching.selectSpace(space)
        switching.leaveLibrary()
        switching.select(
            focused, restoring: reopened.handles[focused].map { PageSessionID(rawValue: $0.rawValue) })
    }
}
