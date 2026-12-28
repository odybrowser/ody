import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class TabClosing {
    package enum Reopenable: Equatable {
        case tabs(CloseGroup.ID)
        case peek(ArchiveEntryID)
    }

    package var toast: (ToastMessage) -> Void = { _ in }
    package var closeWindow: () -> Void = {}
    package var reopenWindow: () -> Void = {}
    package var canReopenWindow: () -> Bool = { false }
    package var isLeaving: (ContentID) -> Bool = { _ in false }
    package var cancelsSignIn: (ContentID) -> Bool = { _ in false }
    package var reopenPeek: (ArchiveEntryID) -> Bool = { _ in false }
    package var holdsPeek: (ArchiveEntryID) -> Bool = { _ in false }
    package var ended: (ContentID) -> Void = { _ in }
    package var unhide: (URL, FolderID) -> Void = { _, _ in }
    package var forgetCreation: (ContentID) -> Void = { _ in }
    package private(set) var stack: [Reopenable] = []
    let records: WindowRecords
    let selection: WindowSelection
    let state: WindowState
    let pages: any TabPages
    let switching: TabSwitching
    let closed: ClosedTabs
    package let undo: any UndoRegistering

    package init(
        records: WindowRecords, selection: WindowSelection, state: WindowState, pages: any TabPages,
        switching: TabSwitching, closed: ClosedTabs, undo: any UndoRegistering
    ) {
        self.records = records
        self.selection = selection
        self.state = state
        self.pages = pages
        self.switching = switching
        self.closed = closed
        self.undo = undo
        closed.shownSpace = { [selection] in selection.shownSpace }
        closed.onReopen = { [weak self] in self?.reopened($0) }
        closed.reclose = { [pages] in pages.reclose($0, in: $1, closed: $2) }
        closed.stage = { [pages] in pages.stage($0, in: $1) }
        closed.pushed = { [weak self] in self?.note(.tabs($0)) }
    }

    package func note(_ closed: Reopenable) {
        stack.removeAll { !isReopenable($0) }
        stack.append(closed)
    }

    private func isReopenable(_ item: Reopenable) -> Bool {
        switch item {
        case .tabs(let group): closed.holds(group)
        case .peek(let entry): holdsPeek(entry)
        }
    }

    package var canReopen: Bool {
        records.kind != .little
            && (selection.reopenable != nil || stack.contains(where: isReopenable) || closed.canReopen
                || canReopenWindow())
    }

    package func close(_ content: ContentID) {
        if cancelsSignIn(content) { return }
        if records.isFavorite(content) {
            if let record = records.content(content), let url = record.address, pages.hasPage(for: content),
                !record.isAt(pages.address(of: content))
            {
                pages.load(url, in: content)
            }
            return switching.deselect(content)
        }
        guard !records.isPinned(content) else { return rest(content) }
        archive([content], named: UndoStrings.archiveTab)
    }

    package func archivePinned(_ content: ContentID) {
        guard records.isPinned(content) else { return close(content) }
        archive([content], named: UndoStrings.archiveTab)
    }

    package func removeFavorite(_ content: ContentID) {
        guard records.isFavorite(content) else { return }
        archive([content], named: UndoStrings.archiveTab)
    }

    package func keepsRowWhenClosedFromSwitcher(_ content: ContentID) -> Bool {
        records.keepsAddress(content) && !records.isInSplit(content)
    }

    package func closeSwitcherItem(_ content: ContentID) {
        guard keepsRowWhenClosedFromSwitcher(content) else { return close(content) }
        if !pages.leave(content) { pages.dropEverywhere(content) }
        selection.deselected.insert(content)
        for (space, selected) in selection.chosen where selected == content {
            switching.show(nil, after: content, in: space)
        }
    }

    package func reopenLast() {
        if let content = selection.reopenable {
            selection.reopenable = nil
            return switching.reveal(content)
        }
        guard records.kind != .little else { return }
        while let last = stack.popLast() {
            switch last {
            case .peek(let entry): if reopenPeek(entry) { return }
            case .tabs(let group):
                guard closed.reopenLast(in: group) != nil else { continue }
                if closed.holds(group) { stack.append(last) }
                return
            }
        }
        if closed.reopenLast() == nil { reopenWindow() }
    }

    package func pageEnded(_ content: ContentID) {
        guard let key = records.key(of: content) else { return }
        let requested = pages.settlesClose(of: content)
        pages.unbind(content)
        guard !requested, !isLeaving(content) else { return }
        guard !records.keepsAddress(content) else {
            pages.forgetFrames(of: content)
            return records.isFavorite(content) ? switching.deselect(content) : rested(content)
        }
        let result = ClosingResult(group: UUID(), closed: [.content(content)])
        finished(result, in: key.context, named: nil, focused: nil, grouped: false)
    }

    package func archive(
        _ contents: [ContentID], named name: String, focused: ContentID? = nil, grouped: Bool = false,
        announcing: Bool = false, then after: @escaping (ClosingResult) -> Void = { _ in }
    ) {
        let keyed = contents.compactMap { content in records.key(of: content) }
        for (context, keys) in Dictionary(grouping: keyed, by: \.context) {
            let ordered = contents.filter { content in keys.contains { $0.content == content } }
            pages.close(ordered, in: context) { [weak self] result in
                self?.undo.grouped {
                    self?.finished(result, in: context, named: name, focused: focused, grouped: grouped)
                    after(result)
                }
                if announcing, !result.closedContents.isEmpty { self?.toast(.undo("Cleared Tabs")) }
            }
        }
    }

    private func rest(_ content: ContentID) {
        if !pages.leave(content) { pages.dropEverywhere(content) }
        rested(content)
    }

    private func rested(_ content: ContentID) {
        guard let space = records.space(of: content) else { return }
        forgetCreation(content)
        let wasSelected = selection.chosen[space] == content
        let next = wasSelected ? switching.next(closing: content, deselecting: true, in: space) : nil
        selection.deselected.insert(content)
        if wasSelected, space == selection.shownSpace { selection.reopenable = content }
        if wasSelected { switching.show(next, after: content, in: space) }
    }

    private func reopened(_ reopened: Reopened) {
        for content in reopened.contents {
            state.created(content)
            guard let tab = records.tab(holding: content), let link = tab.liveLink,
                case .folder(let folder) = records.store(holding: content)?.records.parent(of: .tab(tab.id))
            else { continue }
            unhide(link, folder)
        }
        pages.stage(reopened.handles, in: reopened.context)
        guard let focused = reopened.focused ?? (reopened.restored.count == 1 ? reopened.contents.first : nil),
            let space = records.space(of: focused)
        else { return }
        switching.selectSpace(space)
        switching.leaveLibrary()
        switching.select(focused)
    }
}
