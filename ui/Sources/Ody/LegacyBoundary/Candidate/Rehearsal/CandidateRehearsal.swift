#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    @MainActor
    final class CandidateRehearsal {
        private let model: CandidateModel
        private let legacy: SidebarStore
        private let script: URL
        private let open: (WindowStyle) -> WindowModel?
        private let close: (UUID) -> Void
        private let observer = RehearsalObserver()
        private var report = RehearsalReport()
        private var bindings = RehearsalBindings()
        private var inverses: [String: [TabEdit]] = [:]

        init(
            model: CandidateModel, legacy: SidebarStore, script: URL, open: @escaping (WindowStyle) -> WindowModel?,
            close: @escaping (UUID) -> Void
        ) {
            self.model = model
            self.legacy = legacy
            self.script = script
            self.open = open
            self.close = close
        }

        func run() async {
            report.issues = model.issues.map { "\($0)" }
            report.audit = model.audit
            guard let data = try? Data(contentsOf: script),
                let steps = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]]
            else {
                report.failure = "unreadable script"
                return write()
            }
            for (index, raw) in steps.enumerated() {
                observer.follow(model)
                var entry = RehearsalReport.Entry(index: index, step: raw.keys.first ?? "")
                do {
                    let bound = try JSONSerialization.data(withJSONObject: bindings.bind(raw))
                    try perform(try JSONDecoder().decode(RehearsalStep.self, from: bound), into: &entry)
                } catch let rejection as EditRejection {
                    entry.rejection = rejection
                } catch {
                    entry.failure = "\(error)"
                }
                await RehearsalPause.endEvent()
                observer.drain(into: &entry)
                report.steps.append(entry)
            }
            observer.end()
            write()
        }

        private func perform(_ step: RehearsalStep, into entry: inout RehearsalReport.Entry) throws {
            switch step {
            case .commit(let context, let edits, let label):
                try commit(edits, in: context, as: label ?? "\(context)", into: &entry)
            case .revert(let context, let label):
                let label = label ?? "\(context)"
                try commit(inverses[label] ?? [], in: context, as: label, into: &entry)
            case .close(let window, let context, let tabs, let name, let focused, let handles):
                try attached(window).closed.close(
                    tabs, in: context, named: name, focused: focused, handles: handles ?? [:])
            case .closeContent(let window, let context, let content, let name, let handle):
                try attached(window).closed.close(content, in: context, named: name, handle: handle)
            case .reopenLast(let window): try attached(window).closed.reopenLast()
            case .undo(let window): try attached(window).undo?.undo()
            case .redo(let window): try attached(window).undo?.redo()
            case .restoreArchived(let window, let entry): try attached(window).archive.restore(entry.rawValue)
            case .deleteArchived(let window, let entry): try attached(window).archive.delete(entry.rawValue)
            case .addSpace(let context, let space, let index):
                try model.stores.addSpace(space, in: context, at: index)
            case .removeSpace(let space): try model.stores.removeSpace(space)
            case .moveSpace(let space, let index): model.stores.moveSpace(space, to: index)
            case .openWindow(let surface): entry.opened = openWindow(surface)
            case .closeWindow(let window): close(window.rawValue)
            case .snapshot(let label): entry.snapshot = RehearsalSnapshot(label: label, model: model, legacy: legacy)
            }
        }

        private func commit(
            _ edits: [TabEdit], in context: ContextID, as label: String, into entry: inout RehearsalReport.Entry
        ) throws(EditRejection) {
            guard let store = model.stores.store(context) else { throw EditRejection(.targetUnavailable, "\(context)") }
            let outlines = store.records.spaces.keys.flatMap { space in
                store.records.windows.compactMap { store.outline(of: space, in: $0) }
            }
            let change = try store.commit(edits)
            inverses[label] = change.inverse
            entry.revision = change.revision
            entry.changes = context.isPrivate ? nil : change.changes
            entry.mutations = change.changes.mutations.count
            entry.structural = change.changes.isStructural
            entry.invertible = change.inverse != nil
            entry.affectedOutlines = outlines.filter { $0.isAffected(by: change.changes) }.map {
                RehearsalReport.Outline(space: $0.space, window: $0.window)
            }
        }

        private func attached(_ window: WindowID) throws(EditRejection) -> CandidateWindow {
            guard let attached = model.windows[window] else { throw EditRejection(.targetUnavailable, "\(window)") }
            return attached
        }

        private func openWindow(_ surface: Space.Surface?) -> [String: String] {
            let style: WindowStyle =
                switch surface {
                case .incognito: .standard(sidebarContext: .incognito)
                case .standalone: .standard(sidebarContext: .standalone)
                case .little, nil: .standard(sidebarContext: .global)
                }
            guard surface != .little, let opened = open(style) else { return [:] }
            return bindings.record(opened)
        }

        private func write() {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let beside = script.deletingPathExtension().appendingPathExtension("report.json")
            guard let destination = CandidateConfiguration.inside(beside) else { return }
            try? encoder.encode(report).write(to: destination, options: .atomic)
        }
    }

    extension CandidateModel {
        func rehearse(
            legacy: SidebarStore, opening open: @escaping (WindowStyle) -> WindowModel?,
            closing close: @escaping (UUID) -> Void
        ) {
            guard let script = CandidateConfiguration.rehearsalScript else {
                if AppEngine.environment("MODEL_REHEARSAL") != nil {
                    NSLog("Ody: the rehearsal file is not inside the data directory, not run.")
                }
                return
            }
            let rehearsal = CandidateRehearsal(model: self, legacy: legacy, script: script, open: open, close: close)
            Task { await rehearsal.run() }
        }
    }
#endif
