#if DEBUG
    import AppKit
    import ODK
    import OdyApplication
    import OdyDomain

    @MainActor
    final class ShellRehearsal {
        struct Failure: Error, CustomStringConvertible {
            let description: String
            init(_ description: String) { self.description = description }
        }

        struct Outcome: Encodable {
            var step: String
            var failure: String?
            var notes: [String: String] = [:]
        }

        let delegate: ApplicationDelegate
        var outcomes: [Outcome] = []
        var snapshots: [ShellReport.Snapshot] = []
        var backups: [String: String] = [:]
        private static var running: ShellRehearsal?

        var app: ApplicationScope { delegate.app }
        var windows: BrowserWindows { delegate.windows }

        init(delegate: ApplicationDelegate) {
            self.delegate = delegate
        }

        static func start(_ delegate: ApplicationDelegate) {
            guard let script = CandidateConfiguration.rehearsalScript, let data = try? Data(contentsOf: script) else {
                return
            }
            let rehearsal = ShellRehearsal(delegate: delegate)
            running = rehearsal
            Task {
                do {
                    let steps = try JSONDecoder().decode([ShellStep].self, from: data)
                    for step in steps { await rehearsal.run(step) }
                } catch {
                    rehearsal.outcomes.append(Outcome(step: "script", failure: "\(error)"))
                }
                rehearsal.write()
            }
        }

        func write() {
            CandidateConfiguration.write(
                ShellReport(launch: delegate.launch, outcomes: outcomes, snapshots: snapshots),
                named: "ShellRehearsal.report.json")
        }

        private func run(_ step: ShellStep) async {
            var outcome = Outcome(step: String("\(step)".prefix(120)))
            do {
                outcome.notes = try await perform(step)
            } catch {
                outcome.failure = "\(error)"
            }
            outcomes.append(outcome)
            write()
            try? await Task.sleep(for: .milliseconds(60))
        }

        func scope(_ index: Int) throws -> WindowScope {
            guard app.windows.all.indices.contains(index) else { throw Failure("no window \(index)") }
            return app.windows.all[index]
        }

        func content(_ match: String, in scope: WindowScope) throws -> ContentID {
            for store in scope.records.visible {
                for tab in store.records.tabs.values {
                    for content in tab.contents
                    where content.title.contains(match) || content.address?.absoluteString.contains(match) == true {
                        if scope.records.space(of: content.id) != nil { return content.id }
                    }
                }
            }
            throw Failure("no tab matching \(match)")
        }

        func folder(_ name: String, in scope: WindowScope) throws -> FolderID {
            for store in scope.records.visible {
                if let folder = store.records.folders.values.first(where: { $0.title == name }) { return folder.id }
            }
            throw Failure("no folder \(name)")
        }

        func space(_ name: String) throws -> SpaceID {
            let stores = app.stores
            let found = stores.directory.references.first { stores.store($0.context)?.space($0.space)?.name == name }
            guard let found else { throw Failure("no Space \(name)") }
            return found.space
        }

        func settle(within milliseconds: Int) async throws {
            let deadline = ContinuousClock.now + .milliseconds(milliseconds)
            repeat {
                try await Task.sleep(for: .milliseconds(40))
                let snapshot = app.runtime.snapshot
                if snapshot.pendingCreations == 0, snapshot.closingPages == 0 { return }
            } while ContinuousClock.now < deadline
            throw Failure("creations or closes still pending")
        }

        func menu(_ id: String, in window: NSWindow?) throws -> [String: String] {
            guard let item = NSApp.mainMenu?.item(bound: id), let action = item.action else {
                throw Failure("no menu item \(id)")
            }
            window?.makeKey()
            let target = NSApp.target(forAction: action, to: nil, from: item) as AnyObject?
            let enabled = target.map { ($0 as? NSMenuItemValidation)?.validateMenuItem(item) ?? true } ?? false
            var notes = ["target": target.map { "\(type(of: $0))" } ?? "none", "enabled": "\(enabled)"]
            if enabled { notes["sent"] = "\(NSApp.sendAction(action, to: nil, from: item))" }
            return notes
        }
    }

    extension NSMenu {
        fileprivate func item(bound id: String) -> NSMenuItem? {
            for item in items {
                if (item as? KeyBindableMenuItem)?.arcKeyBindingID == id || item.title == id { return item }
                if let found = item.submenu?.item(bound: id) { return found }
            }
            return nil
        }
    }
#endif
