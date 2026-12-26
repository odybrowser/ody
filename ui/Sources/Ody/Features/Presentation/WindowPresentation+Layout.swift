import OdyDomain

extension WindowPresentation {
    package var slots: [PaneSlot] {
        var slots = (snapshot?.panes ?? []).map(PaneSlot.pane)
        if let pending { slots.insert(.pending, at: min(pending.index, slots.count)) }
        if case .insert(let index) = proposal?.target { slots.insert(.proposal, at: min(index, slots.count)) }
        return slots
    }

    package var orientation: TabLayout.Orientation {
        if let snapshot, snapshot.isSplit { return snapshot.orientation }
        return proposal?.orientation ?? pending?.orientation ?? .horizontal
    }

    package func awaitPane(at index: Int, orientation: TabLayout.Orientation) {
        pending = PendingPane(index: index, orientation: orientation)
    }

    package func endPendingPane() {
        if pending != nil { pending = nil }
    }

    package func resize(from start: [Double], at index: Int, by moved: Double) {
        guard let snapshot, snapshot.isSplit else { return }
        let lengths = PaneMetrics.resized(start, at: index, by: moved)
        preview(PaneMetrics.proportions(lengths, of: snapshot.contents), of: snapshot.tab)
    }

    @discardableResult
    package func equalize(_ lengths: [Double], at index: Int) -> Bool {
        guard let snapshot, snapshot.isSplit else { return false }
        let equal = PaneMetrics.equalized(lengths, at: index)
        preview(PaneMetrics.proportions(equal, of: snapshot.contents), of: snapshot.tab)
        return commitPreview()
    }

    @discardableResult
    package func expandFocused() -> Bool {
        guard let snapshot, snapshot.isSplit, let content = snapshot.focusedContent,
            let proportions = PaneMetrics.expanded(content, among: snapshot.contents, in: extent)
        else { return false }
        preview(proportions, of: snapshot.tab)
        return commitPreview()
    }
}
