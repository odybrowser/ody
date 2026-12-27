import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class TabSwitching {
    package var leaveLibrary: () -> Void = {}
    package var cancelSpaceCreation: () -> Void = {}
    package var bringToFront: () -> Void = {}
    package var openNewTabBar: () -> Void = {}
    package var focused: (Tab) -> ContentID? = { _ in nil }
    let records: WindowRecords
    let selection: WindowSelection
    let state: WindowState
    let pages: any TabPages
    let picks: SidebarPicks
    private let departing: DepartingRows

    package init(
        records: WindowRecords, selection: WindowSelection, state: WindowState, pages: any TabPages,
        picks: SidebarPicks, departing: DepartingRows
    ) {
        self.records = records
        self.selection = selection
        self.state = state
        self.pages = pages
        self.picks = picks
        self.departing = departing
    }

    package func select(
        _ content: ContentID, restoring session: ClosedPageSessionID? = nil, keepingPicks: Bool = false
    ) {
        let space = selection.shownSpace
        guard records.isSelectable(content, in: space) else { return }
        if !keepingPicks { picks.clear() }
        cancelSpaceCreation()
        guard selection.current != content else { return }
        leaveLibrary()
        let presented = records.presented(with: content)
        let current = selection.current
        selection.note(content, after: current)
        if let current, !presented.contains(current) {
            departing.schedule(leaving: current, goingTo: content, in: space)
            for leaving in selection.presented { pages.handOff(leaving) }
        }
        selection.choose(content, in: space)
        for shown in presented {
            markViewed(shown)
            pages.ensure(shown, restoring: shown == content ? session : nil)
        }
    }

    package func show(_ next: ContentID?, after previous: ContentID?, in space: SpaceID) {
        selection.choose(next, in: space)
        guard space == selection.shownSpace else { return }
        if let next {
            selection.note(next, after: previous)
            records.presented(with: next).forEach(markViewed)
        }
        pages.ensurePresented()
    }

    package func reveal(_ content: ContentID) {
        guard let space = records.space(of: content), records.spaces.contains(space) else { return }
        if space != selection.shownSpace {
            leaveLibrary()
            selection.choose(content, in: space)
            selectSpace(space)
        } else {
            select(content)
        }
        bringToFront()
    }

    package func deselect(_ content: ContentID) {
        guard selection.current == content else { return }
        selection.deselected.insert(content)
        selection.reopenable = content
        let space = selection.shownSpace
        show(next(closing: content, deselecting: true, in: space), after: content, in: space)
    }

    package func selectSpace(_ space: SpaceID) {
        guard records.spaces.contains(space) else { return }
        cancelSpaceCreation()
        guard space != selection.shownSpace else { return }
        picks.clear()
        let current = selection.current
        selection.show(space)
        if let shown = selection.current { selection.note(shown, after: current) }
        pages.ensurePresented()
        selection.presented.forEach(markViewed)
        state.saved()
    }

    package func selectSpace(at index: Int) {
        let spaces = records.spaces
        guard spaces.indices.contains(index) else { return }
        leaveLibrary()
        selectSpace(spaces[index])
    }

    package func selectAdjacentSpace(_ offset: Int, wrapping: Bool = true) {
        let spaces = records.spaces
        guard let index = spaces.firstIndex(of: selection.shownSpace),
            wrapping || spaces.indices.contains(index + offset)
        else { return }
        selectSpace(at: (index + offset + spaces.count) % spaces.count)
    }

    package func markViewed(_ content: ContentID) {
        state.viewed(content)
        guard let store = records.store(holding: content), let tab = store.owner(of: content) else { return }
        _ = try? store.commit(.markViewed(tab, at: .now))
    }

    package func next(
        closing content: ContentID, deselecting: Bool, in space: SpaceID, alsoClosing others: Set<ContentID> = []
    ) -> ContentID? {
        selection.next(
            closing: content, deselecting: deselecting, in: space, alsoClosing: others,
            liveness: .init(
                activeAt: { [state] in state.activeAt($0) }, isLive: { [pages] in pages.hasPage(for: $0) }))
    }

    package func showAwaited() {
        for content in selection.presented where !pages.hasPage(for: content) && pages.isHeld(content) {
            pages.ensure(content, restoring: nil)
        }
    }
}
