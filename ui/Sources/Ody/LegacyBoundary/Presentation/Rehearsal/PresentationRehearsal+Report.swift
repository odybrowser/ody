#if DEBUG
    import AppKit
    import OdyApplication
    import OdyDomain

    extension PresentationRehearsal {
        func report(_ label: String) -> PresentationReport {
            let privacy = RuntimePrivacy(legacy)
            let windows = legacy.windows.map { window in
                let hidden = privacy.hides(window: window.id)
                let legacyShown = window.presentation.snapshot
                let storedShown = stored[window.windowID]?.snapshot
                let logged = drainChanges(of: window.windowID)
                let decisions = window.focus.arbiter.drainJournal()
                let surface = window.focus.arbiter.surface()
                return PresentationReport.Window(
                    window: window.id, isPrivate: hidden, legacy: hidden ? nil : legacyShown,
                    stored: hidden ? nil : storedShown, legacyCounts: .init(legacyShown),
                    storedCounts: stored[window.windowID] == nil ? nil : .init(storedShown),
                    slots: window.presentation.slots.count, changes: logged.map(PresentationReport.Change.init),
                    focus: decisions.map { PresentationReport.Focus($0, hidden: hidden) },
                    frontPage: hidden ? nil : surface.target,
                    blockers: surface.blockers.sorted { $0.rawValue < $1.rawValue },
                    keyboard: keyboard(of: window, hidden: hidden))
            }
            let ledger = legacy.pageHosts.ledger
            let held = ledger.pages.values.sorted { $0.ticket < $1.ticket }
            let shown = held.filter { !privacy.hides(page: $0.page.rawValue) }
            return PresentationReport(
                label: label, windows: windows,
                hosts: shown.map {
                    PresentationReport.Host($0)
                },
                privateHosts: held.count - shown.count,
                waitingHosts: ledger.waiting.filter { !privacy.hides(page: $0.page.rawValue) }.map {
                    PresentationReport.Host($0)
                },
                checks: checks(privacy))
        }

        private func keyboard(of model: WindowModel, hidden: Bool) -> PresentationReport.Keyboard {
            let window = model.window
            let responder = window?.firstResponder
            var holder = responder.map { String(describing: type(of: $0)) } ?? "none"
            var held: PageID?
            if let view = responder as? NSView {
                let pages = Array(model.pages.values) + Array(model.peeks.values)
                if let page = pages.first(where: { view.isDescendant(of: $0.view) }) {
                    holder = "page"
                    held = hidden ? nil : PageID(page.id)
                } else if (view as? NSText)?.isFieldEditor == true {
                    holder = "field"
                }
            } else if responder === window {
                holder = "window"
            }
            return PresentationReport.Keyboard(isKey: window?.isKeyWindow ?? false, holder: holder, page: held)
        }

        private func checks(_ privacy: RuntimePrivacy) -> [String] {
            var found: [String] = []
            var live: [PageID: UUID] = [:]
            for window in legacy.windows {
                let keyboard = keyboard(of: window, hidden: true)
                if window.commandBar != nil, keyboard.isKey, keyboard.holder == "page" {
                    found.append("window \(window.id) has the command bar open and a page holds the keyboard")
                }
                guard let shown = window.presentation.snapshot else { continue }
                for page in shown.panes.filter(\.availability.hostsPage).compactMap(\.availability.page) {
                    let view = window.pages.values.first { $0.id == page.rawValue }?.view
                    if view?.window !== window.window {
                        found.append("\(privacy.name(page: page.rawValue)) is shown and its view is not in the window")
                    }
                }
                if shown.focusedPane == nil { found.append("window \(window.id) shows a tab with no focused pane") }
                if abs(shown.shares.reduce(0, +) - 1) > 0.001 {
                    found.append("window \(window.id) shows panes whose shares do not add up")
                }
                for page in shown.panes.compactMap(\.availability.page) {
                    if let other = live[page], other != window.id {
                        found.append("\(privacy.name(page: page.rawValue)) is live in two windows")
                    }
                    live[page] = window.id
                }
            }
            for (page, claim) in legacy.pageHosts.ledger.pages {
                if let shown = live[page], let host = claim.window, host.rawValue != shown {
                    found.append("\(privacy.name(page: page.rawValue)) is hosted outside the window that shows it")
                }
            }
            let ledger = legacy.pageHosts.ledger
            for claim in ledger.waiting {
                guard let holder = ledger.holder(of: claim.page), holder.window == claim.window,
                    holder.pane == claim.pane
                else { continue }
                found.append("\(privacy.name(page: claim.page.rawValue)) has two hosts in one pane")
            }
            return found
        }
    }
#endif
