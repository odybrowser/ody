#if DEBUG
    import AppKit
    import ODK
    import OdyApplication
    import OdyDomain

    @MainActor
    final class RuntimeRehearsal {
        struct Failure: Error, CustomStringConvertible {
            let description: String
            init(_ description: String) { self.description = description }
        }

        struct Outcome {
            var bound: [String: String] = [:]
            var hidden: Set<String> = []
            var windows: [WindowModel] = []
            var report: RuntimeReport?
            var engine: [String: String]?
        }

        private let legacy: SidebarStore
        private let shell: RehearsalShell

        init(legacy: SidebarStore, shell: RehearsalShell) {
            self.legacy = legacy
            self.shell = shell
        }

        func perform(_ step: RuntimeStep) async throws -> Outcome {
            var outcome = Outcome()
            switch step {
            case .settle(let milliseconds): try await settle(within: milliseconds ?? 3000)
            case .wait(let milliseconds): try await Task.sleep(for: .milliseconds(milliseconds))
            case .createProfile(let window, let name, let label):
                guard let profile = try await model(window).createProfile(named: name) else {
                    throw Failure("the engine made no profile")
                }
                outcome.bound["$" + label] = profile.uuidString
            case .batch(let steps):
                for step in steps { try apply(step, into: &outcome) }
            default: try apply(step, into: &outcome)
            }
            return outcome
        }

        private func apply(_ step: RuntimeStep, into outcome: inout Outcome) throws {
            switch step {
            case .bindWindows: outcome.windows = legacy.windows
            case .openLittle(let url):
                guard let opened = shell.openLittle(url) else { throw Failure("no Little window opened") }
                outcome.windows = [opened]
            case .newTab(let window, let url, let label):
                let model = try model(window)
                model.newTab(url)
                if let label, let tab = model.selectedTabID { bind(label, to: tab, of: window, into: &outcome) }
            case .select(let window, let tab): try model(window).select(tab)
            case .selectSpace(let window, let space): try model(window).selectSpace(space)
            case .createSpace(let window, let name, let label):
                let model = try model(window)
                let known = Set(model.state.spaces.map(\.id))
                model.features.spaces.beginCreation()
                model.features.spaces.updateCreation { $0.title = name }
                model.features.spaces.completeCreation(selecting: false)
                guard let created = model.state.spaces.first(where: { !known.contains($0.id) }) else {
                    throw Failure("no Space was created")
                }
                outcome.bound["$" + label] = created.id.uuidString
            case .pin(let window, let tab):
                let model = try model(window)
                model.select(tab)
                model.togglePin()
            case .favorite(let window, let tab): try model(window).favorite(tab, at: nil)
            case .setProfile(let window, let profile, let spaces):
                try model(window).setProfile(profile, forSpaces: spaces)
            case .deleteProfile(let window, let profile):
                guard legacy.deleteProfile(profile, from: try model(window).engine) else {
                    throw Failure("profile \(profile) was not deleted")
                }
            case .closeTab(let window, let tab): try model(window).close(tab)
            case .closeTabs(let window, let tabs): try model(window).archiveTabs(tabs)
            case .splitTabs(let window, let tabs): try model(window).openInSplitView(tabs)
            case .restoreLastClosed(let window): try model(window).restoreLastClosed()
            case .previewArchived(let window, let entry):
                let model = try model(window)
                model.viewLibrary(.archive)
                model.peekArchived(entry)
            case .navigate(let window, let tab, let url): try page(tab, in: window).load(url)
            case .enterAddress(let window, let url):
                let model = try model(window)
                model.features.commandBar.open(.currentTab)
                guard let bar = model.features.commandBar.bar else {
                    throw Failure("window \(window) opened no command bar")
                }
                bar.perform(.open(url, background: false))
            case .goBack(let window, let tab): try model(window).goBack(try page(tab, in: window))
            case .bindPage(let window, let tab, let peek, let label):
                let model = try model(window)
                guard let page = peek == true ? model.peeks[tab] : model.pages[tab] else {
                    throw missing(tab, in: window)
                }
                bind(label, to: page.id, of: window, into: &outcome)
            case .requestWindowClose(let window): shell.requestClose(window)
            case .quit: shell.quit()
            case .scriptQuit(let downloads, let failures, let unlocking, let holding):
                let recoveries: [QuitRecovery] = (failures ?? []).map { $0 == "retry" ? .retry : .stay }
                shell.scriptQuit(downloads ?? [], recoveries, .milliseconds(holding ?? 0)) {
                    if unlocking == true { try? Self.lockDirectory(false) }
                }
            case .answerDialog(let window, let accept):
                let model = try model(window)
                guard let dialog = model.dialog ?? model.dialogs.values.compactMap(\.last).first else {
                    throw Failure("window \(window) shows no dialog")
                }
                model.forget(dialog)
                if accept { dialog.accept() } else { dialog.cancel() }
            case .answerPermission(let window, let allow):
                let model = try model(window)
                guard let request = model.permissionRequest else {
                    throw Failure("window \(window) shows no permission request")
                }
                model.respond(to: request, with: allow ? .allow : .deny)
            case .engine(let name, let arguments):
                guard let control = AppEngine.engineControl else { throw Failure("this engine has no controls") }
                guard let state = control(name, arguments ?? [:]) else { throw Failure("the control \(name) failed") }
                outcome.engine = RuntimePrivacy(legacy).redacted(state)
            case .lockDirectory(let locked): try Self.lockDirectory(locked)
            case .runtime(let label):
                outcome.report = RuntimeReport(label: label, legacy: legacy, quit: shell.quitCoordinator())
            case .settle, .wait, .createProfile, .batch: throw Failure("a batch takes immediate steps only")
            }
        }

        private static func lockDirectory(_ locked: Bool) throws {
            try FileManager.default.setAttributes(
                [.posixPermissions: locked ? 0o555 : 0o755], ofItemAtPath: AppEngine.dataDirectory.path)
        }

        private func settle(within milliseconds: Int) async throws {
            let runtime = legacy.runtime
            let deadline = ContinuousClock.now + .milliseconds(milliseconds)
            repeat {
                try await Task.sleep(for: .milliseconds(40))
                let snapshot = runtime.snapshot
                if snapshot.pendingCreations == 0, snapshot.closingPages == 0 { return }
            } while ContinuousClock.now < deadline
            throw Failure("creations or closes still pending")
        }

        private func model(_ window: UUID) throws -> WindowModel {
            guard let model = legacy.windows.first(where: { $0.id == window }) else {
                throw Failure("no window \(window)")
            }
            return model
        }

        private func page(_ tab: UUID, in window: UUID) throws -> any Page {
            guard let page = try model(window).pages[tab] else { throw missing(tab, in: window) }
            return page
        }

        private func bind(_ label: String, to id: UUID, of window: UUID, into outcome: inout Outcome) {
            outcome.bound["$" + label] = id.uuidString
            if RuntimePrivacy(legacy).hides(window: window) { outcome.hidden.insert("$" + label) }
        }

        private func missing(_ tab: UUID, in window: UUID) -> Failure {
            RuntimePrivacy(legacy).hides(window: window)
                ? Failure("window \(window) holds no such page") : Failure("window \(window) holds no page for \(tab)")
        }
    }
#endif
