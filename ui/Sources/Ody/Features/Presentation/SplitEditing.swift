import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class SplitEditing {
    package var openNewTabBar: () -> Void = {}
    package var joined: () -> Void = {}
    let records: WindowRecords
    let selection: WindowSelection
    let state: WindowState
    let pages: any TabPages
    let switching: TabSwitching
    let presentation: WindowPresentation
    private let waiting: WindowWaitingNavigations

    package init(
        records: WindowRecords, selection: WindowSelection, state: WindowState, pages: any TabPages,
        switching: TabSwitching, presentation: WindowPresentation, waiting: WindowWaitingNavigations
    ) {
        self.records = records
        self.selection = selection
        self.state = state
        self.pages = pages
        self.switching = switching
        self.presentation = presentation
        self.waiting = waiting
    }

    var space: SpaceID { selection.shownSpace }

    package var canAddPane: Bool {
        presentation.pending == nil && records.kind != .little
            && selection.current.map(canAddPane(beside:)) ?? false
    }

    package func canAddPane(beside anchor: ContentID) -> Bool {
        guard let tab = records.tab(holding: anchor) else { return false }
        return home(of: anchor) == space && !(records.isFavorite(anchor) && tab.isSplit)
            && tab.contents.count < Tab.contentLimit
    }

    func canJoin(_ content: ContentID, of anchor: ContentID) -> Bool {
        content != anchor && records.tab(holding: content)?.isSplit == false && home(of: content) == space
            && home(of: anchor) == space
    }

    package func canOpen(_ content: ContentID, beside anchor: ContentID) -> Bool {
        canAddPane(beside: anchor) && canJoin(content, of: anchor)
    }

    package func canOpen(_ content: ContentID) -> Bool {
        selection.current.map { canOpen(content, beside: $0) } ?? false
    }

    package func canOpen(_ contents: [ContentID]) -> Bool {
        guard let anchor = contents.first, contents.count <= Tab.contentLimit else { return false }
        return contents.dropFirst().allSatisfy { canJoin($0, of: anchor) }
    }

    package func open(_ content: ContentID) {
        guard let anchor = selection.current, canOpen(content, beside: anchor) else { return }
        join([content], beside: anchor, taking: [anchor, content])
        switching.select(content)
    }

    package func open(_ contents: [ContentID]) {
        guard let anchor = contents.first, let last = contents.last, canOpen(contents) else { return }
        join(Array(contents.dropFirst()), beside: anchor, taking: contents)
        switching.select(last)
    }

    @discardableResult
    package func join(
        _ contents: [ContentID], beside anchor: ContentID, at index: Int? = nil,
        orientation: TabLayout.Orientation = .horizontal, taking taken: [ContentID], after earlier: [TabEdit] = []
    ) -> Bool {
        guard let target = records.tab(holding: anchor)?.id else { return false }
        let joins = contents.enumerated().compactMap { offset, content in
            records.tab(holding: content).map {
                TabEdit.join($0.id, into: target, at: index.map { $0 + offset }, orientation: orientation)
            }
        }
        return commit(earlier + joins, taking: taken)
    }

    func replace(_ pane: ContentID, with content: ContentID, taking taken: [ContentID], after earlier: [TabEdit]) {
        guard let host = records.tab(holding: pane), let index = host.contents.index(id: pane),
            let arriving = records.tab(holding: content)?.id
        else { return }
        let parted = TabID(records.tab(TabID(pane.rawValue)) == nil ? pane.rawValue : UUID())
        commit(
            earlier + [
                .separate(pane, into: parted),
                .join(arriving, into: host.id, at: index, orientation: host.layout?.orientation),
            ], taking: taken)
    }

    @discardableResult
    package func commit(_ edits: [TabEdit], taking contents: [ContentID]) -> Bool {
        guard let store = records.store(owning: space) else { return false }
        var copies: [(original: ContentID, copy: ContentID)] = []
        var takes: [TabEdit] = []
        for content in contents {
            guard let tab = records.tab(holding: content), !tab.isSplit, tab.liveLink == nil,
                records.keepsAddress(content), let record = tab.contents.first,
                let list = records.ordinaryList(in: records.space(of: content) ?? space)
            else { continue }
            let id = UUID()
            let kept = Content(id: ContentID(id), address: record.address, title: record.title, mute: record.mute)
            let copy = Tab(
                id: TabID(id), contents: [kept], customTitle: tab.customTitle, icon: tab.icon, viewedAt: .now)
            takes.append(.replaceShared(tab.id, with: copy, movingTo: list, at: 0))
            copies.append((content, ContentID(id)))
        }
        guard (try? store.commit(takes + edits)) != nil else { return false }
        if edits.contains(where: { if case .join = $0 { true } else { false } }) { joined() }
        for (original, copy) in copies {
            state.created(copy)
            if let url = pages.liveAddress(of: original) { waiting.hold(url, for: copy, until: .creation) }
            pages.ensure(copy)
        }
        return true
    }

    package func addPane(at index: Int? = nil, orientation: TabLayout.Orientation = .horizontal) {
        guard canAddPane else { return }
        presentation.awaitPane(at: index ?? selection.presented.count, orientation: orientation)
        openNewTabBar()
    }

    package func switchToPane(at index: Int) {
        let contents = selection.presented
        if contents.count > 1, contents.indices.contains(index) { switching.select(contents[index]) }
    }

    package func switchToAdjacentPane(offset: Int) {
        let contents = selection.presented
        guard contents.count > 1, let index = selection.current.flatMap(contents.firstIndex(of:)) else { return }
        switching.select(contents[(index + offset + contents.count) % contents.count])
    }

    private func home(of content: ContentID) -> SpaceID? {
        guard let tab = records.tab(holding: content), tab.liveLink == nil else { return nil }
        if records.isFavorite(content) { return records.isSelectable(content, in: space) ? space : nil }
        return records.space(of: content)
    }
}
