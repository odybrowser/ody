#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    struct PresentationReport: Encodable {
        struct Counts: Encodable {
            let panes: Int
            let live: Int
            let held: Int
            let focusedIndex: Int?
            let isPreviewing: Bool

            init(_ snapshot: TabPresentation?) {
                panes = snapshot?.panes.count ?? 0
                live = snapshot?.panes.count { $0.availability.page != nil } ?? 0
                held = snapshot?.panes.count { $0.availability.holder != nil } ?? 0
                focusedIndex = snapshot.flatMap { shown in shown.panes.firstIndex { $0.id == shown.focused } }
                isPreviewing = snapshot?.isPreviewing ?? false
            }
        }

        struct Change: Encodable {
            let reason: PresentationChange.Reason
            let generation: UInt64
            let left: Int
            let joined: Int
            let focusMoved: Bool

            init(_ change: PresentationChange) {
                reason = change.reason
                generation = change.generation
                left = change.left.count
                joined = change.joined.count
                focusMoved = change.focusMoved
            }
        }

        struct Focus: Encodable {
            let reason: FocusReason
            let outcome: String
            let page: PageID?
            let generation: UInt64

            init(_ decision: FocusDecision, hidden: Bool) {
                reason = decision.intent.reason
                generation = decision.intent.generation
                switch decision.outcome {
                case .applied(let applied):
                    outcome = "applied"
                    page = hidden ? nil : applied
                case .awaitsHost(let awaited):
                    outcome = "awaits host"
                    page = hidden ? nil : awaited
                case .blocked(let blocker):
                    outcome = "blocked by \(blocker.rawValue)"
                    page = hidden ? nil : decision.intent.page
                case .waiting, .notTheTarget, .noTarget, .replaced, .cancelled, .windowClosed:
                    outcome = "\(decision.outcome)"
                    page = hidden ? nil : decision.intent.page
                }
            }
        }

        struct Window: Encodable {
            let window: UUID
            let isPrivate: Bool
            let legacy: TabPresentation?
            let stored: TabPresentation?
            let legacyCounts: Counts
            let storedCounts: Counts?
            let slots: Int
            let changes: [Change]
            let focus: [Focus]
            let frontPage: PageID?
            let blockers: [FocusBlocker]
            let keyboard: Keyboard
        }

        struct Keyboard: Encodable {
            let isKey: Bool
            let holder: String
            let page: PageID?
            let focusedElsewhere: Int
        }

        struct Host: Encodable {
            let page: PageID
            let window: WindowID?
            let pane: PaneID?
            let generation: UInt64
            let covers: Bool

            init(_ claim: HostClaim) {
                page = claim.page
                window = claim.window
                pane = claim.pane
                generation = claim.generation
                covers = claim.covers
            }
        }

        let label: String
        let windows: [Window]
        let hosts: [Host]
        let privateHosts: Int
        let waitingHosts: [Host]
        let checks: [String]
    }
#endif
