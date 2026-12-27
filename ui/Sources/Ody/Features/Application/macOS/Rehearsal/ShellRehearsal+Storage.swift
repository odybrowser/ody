#if DEBUG
    import AppKit
    import OdyApplication
    import OdyDomain
    import OdyPersistence

    extension ShellRehearsal {
        func storage(_ step: ShellStep) throws -> [String: String] {
            let storage = app.storage
            switch step {
            case .capture: return ["captured": "\(app.capture())"]
            case .flush: return ["flushed": "\(storage.captureAndFlush())"]
            case .backup(let name):
                let backup = try storage.backup(reason: "rehearsal")
                backups[name ?? "last"] = backup.id
                return ["backup": backup.id]
            case .restoreBackup(let name):
                let listed = storage.backups.list()
                guard
                    let backup = name == "latest"
                        ? listed.first : listed.first(where: { $0.id == backups[name] ?? name })
                else {
                    throw Failure("no backup \(name)")
                }
                let manifest = try storage.restore(backup)
                return ["generation": "\(manifest.id)"]
            case .armFault(let database, let kind, let times):
                guard let kind = FaultProbe.Kind(rawValue: kind) else { throw Failure("no fault \(kind)") }
                let name =
                    try database.hasPrefix("space:")
                    ? app.stores.directory.context(of: space(String(database.dropFirst(6))))?.profile.rawValue
                        .uuidString : database
                FaultProbe.shared.arm(name ?? database, kind: kind, times: times ?? 1)
            case .lockDirectory(let locked):
                try FileManager.default.setAttributes(
                    [.posixPermissions: locked ? 0o555 : 0o755], ofItemAtPath: AppEngine.dataDirectory.path)
            case .scriptQuit(let downloads, let failures):
                delegate.quitDownloads.scripted = downloads ?? []
                delegate.quitFailure.scripted = (failures ?? []).map { $0 == "retry" ? .retry : .stay }
            case .quit: delegate.terminateFromRunLoop()
            case .crash:
                write()
                exit(9)
            default: throw Failure("unhandled step")
            }
            return [:]
        }
    }
#endif
