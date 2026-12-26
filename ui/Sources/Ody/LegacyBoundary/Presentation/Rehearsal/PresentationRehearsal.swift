#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    @MainActor
    final class PresentationRehearsal {
        private let model: CandidateModel
        let legacy: SidebarStore
        private(set) var stored: [WindowID: WindowPresentation] = [:]
        private var changes: [WindowID: [PresentationChange]] = [:]
        private var followed: Set<WindowID> = []

        init(model: CandidateModel, legacy: SidebarStore) {
            self.model = model
            self.legacy = legacy
        }

        func follow() {
            for window in legacy.windows where followed.insert(window.windowID).inserted {
                let earlier = window.presentation.changed
                window.presentation.changed = { [weak self, id = window.windowID] change in
                    earlier(change)
                    self?.changes[id, default: []].append(change)
                }
            }
        }

        func perform(_ step: PresentationStep) throws -> PresentationReport? {
            switch step {
            case .presentation(let label): return report(label)
            case .previewPanes(let window, let shares, let stored):
                let presentation = try presentation(of: window, stored: stored == true)
                guard let shown = presentation.snapshot, shown.panes.count == shares.count else {
                    throw RuntimeRehearsal.Failure("window \(window) shows no tab with \(shares.count) panes")
                }
                presentation.preview(
                    Dictionary(uniqueKeysWithValues: zip(shown.contents, shares)), of: shown.tab)
            case .commitPanes(let window, let stored):
                guard try presentation(of: window, stored: stored == true).commitPreview() else {
                    throw RuntimeRehearsal.Failure("window \(window) had no preview to commit")
                }
            case .cancelPanes(let window, let stored):
                try presentation(of: window, stored: stored == true).cancelPreview()
            case .expandPane(let window):
                let presentation = try presentation(of: window, stored: false)
                if presentation.extent == 0 { presentation.extent = 1200 }
                guard presentation.expandFocused() else {
                    throw RuntimeRehearsal.Failure("window \(window) expanded no pane")
                }
            case .showStored(let window, let content):
                try presentation(of: window, stored: true).show(content.map { ContentID($0) })
            case .settleStored(let window):
                try presentation(of: window, stored: true).settle(reason: .records)
            case .commandBar(let window, let open):
                let model = try self.window(window)
                if open { model.features.commandBar.open(.newTab) } else { model.features.commandBar.close() }
            case .focusPane(let window, let index):
                let model = try self.window(window)
                guard let shown = model.presentation.snapshot, shown.panes.indices.contains(index) else {
                    throw RuntimeRehearsal.Failure("window \(window) shows no pane \(index)")
                }
                model.select(shown.panes[index].content.rawValue)
            case .requestFocus(let window, let reason):
                try self.window(window).focus.request(reason)
            case .closePeek(let window):
                try self.window(window).closePeekAtOnce()
            }
            return nil
        }

        func drainChanges(of window: WindowID) -> [PresentationChange] {
            changes.removeValue(forKey: window) ?? []
        }

        private func window(_ id: UUID) throws -> WindowModel {
            guard let open = legacy.windows.first(where: { $0.id == id }) else {
                throw RuntimeRehearsal.Failure("no window \(id)")
            }
            return open
        }

        private func presentation(of window: UUID, stored wanted: Bool) throws -> WindowPresentation {
            let open = try self.window(window)
            guard wanted else { return open.presentation }
            if let known = stored[open.windowID] { return known }
            let source = StorePresentationSource(window: open.windowID, stores: model.stores, runtime: legacy.runtime)
            let made = WindowPresentation(window: open.windowID, source: source)
            stored[open.windowID] = made
            return made
        }
    }
#endif
