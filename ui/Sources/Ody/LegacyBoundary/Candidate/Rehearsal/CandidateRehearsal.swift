#if DEBUG
    import AppKit
    import OdyApplication
    import OdyDomain

    @MainActor
    final class CandidateRehearsal {
        let model: CandidateModel
        let legacy: SidebarStore
        private let script: URL
        let shell: RehearsalShell
        private let runtime: RuntimeRehearsal
        private let presentation: PresentationRehearsal
        private let sidebar: SidebarRehearsal
        private let features: FeatureRehearsal
        private let services: ServiceRehearsal
        let observer = RehearsalObserver()
        private var report = RehearsalReport()
        var bindings = RehearsalBindings()
        var inverses: [String: [TabEdit]] = [:]

        init(model: CandidateModel, legacy: SidebarStore, script: URL, shell: RehearsalShell) {
            self.model = model
            self.legacy = legacy
            self.script = script
            self.shell = shell
            runtime = RuntimeRehearsal(legacy: legacy, shell: shell)
            presentation = PresentationRehearsal(model: model, legacy: legacy)
            sidebar = SidebarRehearsal(model: model, legacy: legacy)
            features = FeatureRehearsal(legacy: legacy)
            services = ServiceRehearsal(model: model, legacy: legacy)
        }

        func run() async {
            report.launch = model.storage.launch
            guard let data = try? Data(contentsOf: script),
                let steps = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]]
            else {
                report.failure = "unreadable script"
                return write()
            }
            let ending = NotificationCenter.default.addObserver(
                forName: NSApplication.willTerminateNotification, object: nil, queue: .main
            ) { [weak self] _ in MainActor.assumeIsolated { self?.finish(as: "terminated") } }
            for (index, raw) in steps.enumerated() {
                observer.follow(model)
                presentation.follow()
                var entry = RehearsalReport.Entry(index: index, step: raw.keys.first ?? "")
                do {
                    let bound = try JSONSerialization.data(withJSONObject: bindings.bind(raw))
                    if RuntimeStep.handles(entry.step) {
                        take(
                            try await runtime.perform(try JSONDecoder().decode(RuntimeStep.self, from: bound)),
                            into: &entry)
                    } else if PresentationStep.handles(entry.step) {
                        entry.presentation = try presentation.perform(
                            try JSONDecoder().decode(PresentationStep.self, from: bound))
                    } else if SidebarStep.handles(entry.step) {
                        let outcome = try await sidebar.perform(
                            try JSONDecoder().decode(SidebarStep.self, from: bound))
                        bindings.set(outcome.bound)
                        entry.bound = outcome.bound.isEmpty ? nil : outcome.bound
                        entry.sidebar = outcome.report
                        entry.favorites = outcome.favorites
                        entry.drag = outcome.drag
                    } else if FeatureStep.handles(entry.step) {
                        let outcome = try features.perform(try JSONDecoder().decode(FeatureStep.self, from: bound))
                        entry.features = outcome.report
                        entry.notes = outcome.notes.isEmpty ? nil : outcome.notes
                    } else if ServiceStep.handles(entry.step) {
                        let outcome = try await services.perform(
                            try JSONDecoder().decode(ServiceStep.self, from: bound))
                        bindings.set(outcome.bound)
                        entry.bound = outcome.bound.isEmpty ? nil : outcome.bound
                        entry.notes = outcome.notes.isEmpty ? nil : outcome.notes
                    } else if StorageStep.handles(entry.step) {
                        let storage = StorageRehearsal(model: model, legacy: legacy, shell: shell)
                        take(
                            try await storage.perform(try JSONDecoder().decode(StorageStep.self, from: bound)),
                            into: &entry)
                    } else {
                        try perform(try JSONDecoder().decode(RehearsalStep.self, from: bound), into: &entry)
                    }
                } catch let rejection as EditRejection {
                    entry.rejection = rejection
                } catch TransferFailure.rejected(let rejection) {
                    entry.rejection = rejection
                } catch {
                    entry.failure = "\(error)"
                }
                await RehearsalPause.endEvent()
                observer.drain(into: &entry)
                report.steps.append(entry)
                write()
            }
            NotificationCenter.default.removeObserver(ending)
            observer.end()
            finish(as: "completed")
        }

        private func finish(as ending: String) {
            report.ending = ending
            report.final = RuntimeReport(label: ending, legacy: legacy, quit: shell.quitCoordinator())
            write()
        }

        private func take(_ outcome: StorageRehearsal.Outcome, into entry: inout RehearsalReport.Entry) {
            var bound = outcome.bound
            if let window = outcome.window { bound.merge(bindings.record(window)) { _, new in new } }
            bindings.set(outcome.bound)
            entry.bound = bound.isEmpty ? nil : bound
            entry.storage = outcome.report
            entry.notes = outcome.notes.isEmpty ? nil : outcome.notes
        }

        private func take(_ outcome: RuntimeRehearsal.Outcome, into entry: inout RehearsalReport.Entry) {
            var bound = outcome.bound.filter { !outcome.hidden.contains($0.key) }
            for window in outcome.windows { bound.merge(bindings.record(window)) { _, new in new } }
            bindings.set(outcome.bound)
            entry.bound = bound.isEmpty ? nil : bound
            entry.privateBound = outcome.hidden.isEmpty ? nil : outcome.hidden.count
            entry.runtime = outcome.report
            entry.engine = outcome.engine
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
        func rehearse(legacy: SidebarStore, shell: RehearsalShell) {
            guard let script = CandidateConfiguration.rehearsalScript else {
                if AppEngine.environment("MODEL_REHEARSAL") != nil {
                    NSLog("Ody: the rehearsal file is not inside the data directory, not run.")
                }
                return
            }
            let rehearsal = CandidateRehearsal(model: self, legacy: legacy, script: script, shell: shell)
            Task { await rehearsal.run() }
        }
    }
#endif
