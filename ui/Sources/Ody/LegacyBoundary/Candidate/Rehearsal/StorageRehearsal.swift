#if DEBUG
    import AppKit
    import OdyApplication
    import OdyDomain
    import OdyPersistence

    @MainActor
    struct StorageRehearsal {
        struct Failure: Error, CustomStringConvertible {
            let description: String
            init(_ description: String) { self.description = description }
        }

        struct Outcome {
            var bound: [String: String] = [:]
            var report: StorageReport?
            var notes: [String: String] = [:]
            var window: WindowModel?
        }

        let model: CandidateModel
        let legacy: SidebarStore
        let shell: RehearsalShell

        var storage: CandidateStorage { model.storage }

        func perform(_ step: StorageStep) async throws -> Outcome {
            var outcome = Outcome()
            switch step {
            case .storage(let label): outcome.report = StorageReport(label: label, model: model)
            case .captureStorage: storage.capture()
            case .flushStorage: outcome.notes["saved"] = "\(storage.coordinator.flush())"
            case .setWritePolicy(let delay, let maximumWait, let retryDelay, let pendingLimit):
                var policy = WritePolicy()
                if let delay { policy.delay = .milliseconds(delay) }
                if let maximumWait { policy.maximumWait = .milliseconds(maximumWait) }
                if let retryDelay { policy.retryDelay = .milliseconds(retryDelay) }
                if let pendingLimit { policy.pendingLimit = pendingLimit }
                storage.coordinator.setPolicy(policy)
            case .armFault(let database, let kind, let times):
                guard let kind = FaultProbe.Kind(rawValue: kind) else { throw Failure("unknown fault \(kind)") }
                FaultProbe.shared.arm(database, kind: kind, times: times ?? 1)
            case .lockStorage(let locked): try Self.lock(storage, locked)
            case .reimport: outcome.notes = try reimport()
            case .openContext(let profile): _ = try storage.openContext(profile)
            case .transfer(let step, let move, let request, let label):
                try await transfer(step, move, request, label, into: &outcome)
            case .recoverTransfers:
                for resolution in storage.transfers.recover() {
                    outcome.notes["\(resolution.move)"] = resolution.actions.map(\.rawValue).joined(separator: ",")
                }
            case .crash: kill(getpid(), SIGKILL)
            case .backup(let reason, let label):
                let backup = try storage.backup(reason: reason ?? "manual")
                outcome.notes["backup"] = backup.id
                if let label { outcome.bound["$" + label] = backup.id }
            case .damageBackup(let backup, let mode): try damage(backup, mode)
            case .restoreBackup(let backup, let direct): outcome.notes = try restore(backup, direct: direct == true)
            case .reopenClosedWindow(let window): outcome.window = try reopen(window, into: &outcome)
            }
            return outcome
        }

        static func lock(_ storage: CandidateStorage, _ locked: Bool) throws {
            let files = storage.generation.files
            for directory in [files.directory, files.contexts] {
                try FileManager.default.setAttributes(
                    [.posixPermissions: locked ? 0o500 : 0o700], ofItemAtPath: directory.path)
            }
        }

        private func transfer(
            _ step: String, _ move: MoveID?, _ request: TransferRequest?, _ label: String?, into outcome: inout Outcome
        ) async throws {
            let transfers = storage.transfers
            func known() throws -> MoveID {
                guard let move else { throw Failure("the step needs a move") }
                return move
            }
            func asked() throws -> TransferRequest {
                guard let request else { throw Failure("the step needs a request") }
                return request
            }
            switch step {
            case "prepare":
                let plan = try transfers.prepare(try asked())
                outcome.bound["$" + (label ?? "move")] = "\(plan.id)"
                outcome.notes["tab"] = "\(plan.recreated.id)"
            case "run": outcome.bound["$" + (label ?? "move")] = "\(try await transfers.run(try asked()))"
            case "approve": try await transfers.approve(try known())
            case "stage": try transfers.stage(try known())
            case "decide": try transfers.decide(try known())
            case "publish": try transfers.publish(try known())
            case "acknowledge": try transfers.acknowledge(try known())
            case "retire": try transfers.retire(try known())
            case "release": try transfers.release(try known())
            case "cancel": try transfers.cancel(try known())
            default: throw Failure("unknown transfer step \(step)")
            }
        }

        private func reimport() throws -> [String: String] {
            let importer = LegacyImporter(directory: AppEngine.dataDirectory, layout: storage.layout)
            let before = LegacySource.digests(in: AppEngine.dataDirectory)
            let staged = try importer.stage(fallback: legacy.state)
            defer { staged.staging.discard() }
            let recorded = try storage.generation.application.lastImport()
            return [
                "sourceUnchanged": "\(recorded?.record.sources == before)",
                "inputsUntouched": "\(LegacySource.digests(in: AppEngine.dataDirectory) == before)",
                "sameMappings": "\(recorded?.mappings == staged.contents.mappings)",
                "sameAttributes": "\(recorded?.attributes == staged.contents.attributes)",
                "sameUnplaced": "\(recorded?.unplaced == staged.contents.unplaced)",
                "sameAccounting": "\(recorded?.record.accounting == staged.contents.record.accounting)",
                "mappings": "\(staged.contents.mappings.count)",
                "auditFailures": "\(staged.audit.failures.count)",
                "stagedGeneration": staged.staging.id.uuidString,
            ]
        }
    }
#endif
