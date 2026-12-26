import OdyDomain

@MainActor
package final class FocusArbiter {
    package static let journalLimit = 64

    package var surface: () -> FocusSurface = {
        FocusSurface(isOpen: false, blockers: [], target: nil, generation: 0)
    }
    package var isHosted: (PageID) -> Bool = { _ in true }
    package var apply: (PageID) -> Void = { _ in }
    package private(set) var journal: [FocusDecision] = []
    package private(set) var pending: FocusIntent?
    private var lastTicket: UInt64 = 0

    package init() {}

    @discardableResult
    package func request(_ reason: FocusReason, page: PageID? = nil) -> FocusOutcome {
        lastTicket += 1
        let intent = FocusIntent(ticket: lastTicket, reason: reason, page: page, generation: surface().generation)
        if let waiting = pending {
            pending = nil
            record(waiting, .replaced)
        }
        guard reason.waitsATurn else { return settle(intent) }
        pending = intent
        return .waiting
    }

    @discardableResult
    package func flush() -> FocusOutcome? {
        guard let waiting = pending else { return nil }
        pending = nil
        return settle(waiting)
    }

    package func cancel(windowClosed: Bool = false) {
        guard let waiting = pending else { return }
        pending = nil
        record(waiting, windowClosed ? .windowClosed : .cancelled)
    }

    package func drainJournal() -> [FocusDecision] {
        defer { journal = [] }
        return journal
    }

    private func settle(_ intent: FocusIntent) -> FocusOutcome {
        var outcome = outcome(of: intent, on: surface())
        if case .applied(let page) = outcome, !isHosted(page) { outcome = .awaitsHost(page) }
        record(intent, outcome)
        if case .applied(let page) = outcome { apply(page) }
        return outcome
    }

    private func outcome(of intent: FocusIntent, on surface: FocusSurface) -> FocusOutcome {
        guard surface.isOpen else { return .windowClosed }
        let order: [FocusBlocker] = [.commandBar, .dialog, .extensionRequest, .sidebarPreview]
        if let blocker = order.first(where: { intent.reason.yieldsTo.contains($0) && surface.blockers.contains($0) }) {
            return .blocked(blocker)
        }
        if intent.reason.namesItsPage { return intent.page.map(FocusOutcome.applied) ?? .noTarget }
        guard let target = surface.target else { return .noTarget }
        if let named = intent.page, named != target { return .notTheTarget }
        return .applied(target)
    }

    private func record(_ intent: FocusIntent, _ outcome: FocusOutcome) {
        journal.append(FocusDecision(intent: intent, outcome: outcome))
        if journal.count > Self.journalLimit { journal.removeFirst(journal.count - Self.journalLimit) }
    }
}
