import Observation
import OdyDomain
import OdyIdentity

@MainActor
@Observable
package final class WindowPresentation {
    package let window: WindowID
    package var changed: (PresentationChange) -> Void = { _ in }
    package var proposal: PaneProposal?
    package internal(set) var pending: PendingPane?
    @ObservationIgnored package var extent: Double = 0
    @ObservationIgnored private let source: any PresentationSource
    private var shown: TabID?
    private var focus = PaneFocus()
    private var preview: LayoutPreview?
    @ObservationIgnored private var registry = PaneRegistry()
    @ObservationIgnored private var last: TabPresentation?
    @ObservationIgnored package private(set) var generation: UInt64 = 0

    package init(window: WindowID, source: any PresentationSource) {
        self.window = window
        self.source = source
    }

    package var snapshot: TabPresentation? {
        shown.flatMap(source.tab).map(snapshot(of:))
    }

    package var shownTab: TabID? { shown }

    package func hosts(_ page: PageID, in pane: PaneID, alone: Bool) -> Bool {
        (slots.count <= 1) == alone && snapshot?.pane(pane)?.availability.page == page
    }

    package func focusedContent(of tab: TabID) -> ContentID? {
        source.tab(tab).flatMap { focus.focus(in: tab, among: $0.contents) }
    }

    package func remember(_ content: ContentID) {
        guard let tab = source.tab(showing: content) else { return }
        update { $0.prefer(content, in: tab.id) }
    }

    package func show(_ content: ContentID?, reason: PresentationChange.Reason = .selection) {
        let tab = content.flatMap(source.tab(showing:))
        if let content, let tab {
            update {
                $0.prefer(content, in: tab.id)
                $0.settle(tab.id, among: tab.contents)
            }
        }
        if shown != tab?.id {
            shown = tab?.id
            preview = nil
        } else if let held = preview, tab.map(held.applies) != true {
            preview = nil
        }
        publish(reason)
    }

    package func settle(reason: PresentationChange.Reason) {
        let tab = shown.flatMap(source.tab) ?? followed()
        if let tab { update { $0.settle(tab.id, among: tab.contents) } }
        if shown != tab?.id { shown = tab?.id }
        if let held = preview, tab.map(held.applies) != true { preview = nil }
        publish(reason)
    }

    package func forget(where survives: (TabID) -> Bool, contents: (ContentID) -> Bool) {
        focus.keep(where: survives)
        registry.keep(where: contents)
    }

    package func preview(_ proportions: [ContentID: Double], of tab: TabID) {
        let proposed = LayoutPreview(tab: tab, proportions: proportions)
        guard tab == shown, source.tab(tab).map(proposed.applies) == true else { return }
        preview = proposed
    }

    @discardableResult
    package func commitPreview() -> Bool {
        guard let held = preview, let tab = source.tab(held.tab), held.applies(to: tab) else {
            preview = nil
            return false
        }
        preview = nil
        return source.commit(held.layout(over: tab.committed), of: tab)
    }

    package func cancelPreview() {
        preview = nil
    }

    private func followed() -> PresentedTab? {
        guard let shown, let content = focus.preference(in: shown), let tab = source.tab(showing: content) else {
            return nil
        }
        update { $0.prefer(content, in: tab.id) }
        return tab
    }

    private func update(_ change: (inout PaneFocus) -> Void) {
        var changed = focus
        change(&changed)
        if changed != focus { focus = changed }
    }

    private func snapshot(of tab: PresentedTab) -> TabPresentation {
        let held = preview.flatMap { $0.applies(to: tab) ? $0 : nil }
        let layout = held?.layout(over: tab.committed) ?? tab.committed
        let shares = layout.shares(of: tab.contents)
        let focused = focus.focus(in: tab.id, among: tab.contents)
        let panes = zip(tab.contents, shares).map { content, share in
            PresentedPane(
                id: registry.pane(for: content), content: content,
                availability: source.availability(of: content, in: tab.context), share: share)
        }
        return TabPresentation(
            tab: tab.id, context: tab.context, panes: panes, focused: focused.map { registry.pane(for: $0) },
            orientation: layout.orientation, isPreviewing: held != nil, generation: generation)
    }

    private func publish(_ reason: PresentationChange.Reason) {
        let current = snapshot
        guard current.map({ !$0.hasSameStructure(as: last) }) ?? (last != nil) else { return }
        generation += 1
        let settled = shown.flatMap(source.tab).map(snapshot(of:))
        let change = PresentationChange(previous: last, current: settled, reason: reason, generation: generation)
        last = settled
        changed(change)
    }
}
