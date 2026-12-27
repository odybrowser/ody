import Foundation
import OdyDomain
import OdyIdentity

extension TabClosing {
    package func closeTogether(
        _ contents: [ContentID], named name: String? = nil, announcing: Bool = true,
        selectingInstead kept: ContentID? = nil, then after: @escaping (ClosingResult) -> Void = { _ in }
    ) {
        guard !contents.isEmpty else { return }
        let closing = Set(contents)
        let focused = selection.current.flatMap { closing.contains($0) ? $0 : nil }
        if let selected = focused {
            let space = selection.shownSpace
            let next =
                kept.flatMap { records.isSelectable($0, in: space) ? $0 : nil }
                ?? switching.next(closing: selected, deselecting: false, in: space, alsoClosing: closing)
            switching.show(next, after: nil, in: space)
        }
        archive(
            contents, named: name ?? UndoStrings.clearTabs(contents.count), focused: focused, grouped: true,
            announcing: announcing, then: after)
    }

    package func archiveTogether(_ tabs: [TabID]) {
        let selected = selection.current
        let contents = tabs.flatMap { records.tab($0)?.contents.ids.elements ?? [] }
        closeTogether(
            contents.filter { $0 != selected } + contents.filter { $0 == selected },
            named: tabs.count == 1 ? UndoStrings.archiveTab : UndoStrings.archiveTabs, announcing: false)
    }

    package func closeSplit(_ tab: TabID) {
        guard let record = records.tab(tab), record.isSplit else { return }
        closeTogether(record.contents.ids.reversed(), named: UndoStrings.archiveTabs, announcing: false)
    }

    package func closeSplitPages(_ tab: TabID) {
        guard let record = records.tab(tab), let first = record.contents.ids.first,
            let space = records.space(of: first)
        else { return }
        if let chosen = selection.chosen[space], record.contents[id: chosen] != nil {
            selection.choose(nil, in: space)
        }
        for content in record.contents.ids where pages.isLive(content) { close(content) }
    }

    package var canClearTabs: Bool { !records.ordinary(in: selection.shownSpace).isEmpty }

    package func clearsAllTabs(in space: SpaceID) -> Bool {
        let rows = records.ordinaryTabs(in: space).map(\.id)
        let selected = selection.chosen[space].flatMap { records.tab(holding: $0)?.id }
        return rows.count == 1 || !(selected.map(rows.contains) ?? false)
    }

    package func clearTabs(in space: SpaceID? = nil) {
        let space = space ?? selection.shownSpace
        var contents = records.ordinary(in: space)
        if !clearsAllTabs(in: space) {
            let presented = selection.presented
            contents.removeAll(where: presented.contains)
        }
        closeTogether(
            contents.sorted { state.activeAt($0) ?? .distantPast < state.activeAt($1) ?? .distantPast })
    }

    package func archive(below content: ContentID) {
        guard let space = records.space(of: content) else { return }
        let contents = records.ordinary(in: space)
        guard let index = contents.firstIndex(of: content) else { return }
        closeTogether(contents[(index + 1)...].reversed())
    }

    package func archive(above content: ContentID) {
        guard let space = records.space(of: content) else { return }
        let contents = records.ordinary(in: space)
        guard let index = contents.firstIndex(of: content) else { return }
        closeTogether(contents[..<index].reversed(), selectingInstead: content)
    }

    package func archiveOthers(keeping kept: [ContentID]) {
        guard let first = kept.first, let space = records.space(of: first) else { return }
        closeTogether(records.ordinary(in: space).filter { !kept.contains($0) }.reversed(), selectingInstead: first)
    }

    package func hasOthers(than kept: [ContentID]) -> Bool {
        guard let first = kept.first, let space = records.space(of: first) else { return false }
        return records.ordinary(in: space).contains { !kept.contains($0) }
    }
}
