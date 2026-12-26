#if DEBUG
    import OdyApplication
    import OdyDomain

    extension CandidateRehearsal {
        func perform(_ step: RehearsalStep, into entry: inout RehearsalReport.Entry) throws {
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
            case .closeThroughRuntime(let window, let context, let tabs, let name, let focused):
                try close(tabs, in: context, of: window, named: name, focused: focused)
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
            case .closeWindow(let window): shell.close(window.rawValue)
            case .snapshot(let label): entry.snapshot = RehearsalSnapshot(label: label, model: model, legacy: legacy)
            }
        }

        func commit(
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

        func close(
            _ tabs: [TabID], in context: ContextID, of window: WindowID, named name: String, focused: ContentID?
        ) throws(EditRejection) {
            let closed = try attached(window).closed
            let contents = tabs.flatMap { model.stores.store(context)?.tab($0)?.contents.ids.elements ?? [] }
            legacy.runtime.close(contents, in: context) { [observer] result in
                var rejection: EditRejection?
                do throws(EditRejection) {
                    try closed.record(result, in: context, named: name, focused: focused)
                } catch {
                    rejection = error
                }
                observer.note(result, in: context, rejection: rejection)
            }
        }

        func attached(_ window: WindowID) throws(EditRejection) -> CandidateWindow {
            guard let attached = model.windows[window] else { throw EditRejection(.targetUnavailable, "\(window)") }
            return attached
        }

        func openWindow(_ surface: Space.Surface?) -> [String: String] {
            let style: WindowStyle =
                switch surface {
                case .incognito: .standard(sidebarContext: .incognito)
                case .standalone: .standard(sidebarContext: .standalone)
                case .little, nil: .standard(sidebarContext: .global)
                }
            guard surface != .little, let opened = shell.open(style) else { return [:] }
            return bindings.record(opened)
        }
    }
#endif
