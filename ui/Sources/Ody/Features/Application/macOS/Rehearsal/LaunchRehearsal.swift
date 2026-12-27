#if DEBUG
    import Foundation
    import OdyPersistence

    @MainActor
    enum LaunchRehearsal {
        static var directory: URL? {
            guard let path = AppEngine.environment("DATA_DIRECTORY"),
                let directory = canonical(URL(fileURLWithPath: path, isDirectory: true))
            else { return nil }
            return applicationSupport.contains { contains($0, directory) } ? nil : directory
        }

        static var script: URL? {
            guard let directory, let path = AppEngine.environment("MODEL_REHEARSAL") else { return nil }
            return inside(URL(fileURLWithPath: path, relativeTo: directory))
        }

        static var availableProfiles: Set<UUID>? {
            guard directory != nil else { return nil }
            return AppEngine.environment("STORAGE_PROFILES").map { listed in
                Set(listed.split(separator: ",").compactMap { UUID(uuidString: String($0)) })
            }
        }

        static func prepare() {
            guard directory != nil else { return }
            ApplicationLaunch.presentsAlerts = script == nil && AppEngine.environment("STORAGE_RECOVERY") == nil
            ApplicationLaunch.scriptedRecovery = AppEngine.environment("STORAGE_RECOVERY").flatMap(Int.init)
            let fault = AppEngine.environment("STORAGE_FAULT")?.split(separator: ":").map(String.init) ?? []
            if fault.count == 3, let kind = FaultProbe.Kind(rawValue: fault[1]), let times = Int(fault[2]) {
                FaultProbe.shared.arm(fault[0], kind: kind, times: times)
            }
        }

        static func write<Report: Encodable>(_ report: Report, named name: String) {
            guard let directory, let destination = inside(directory.appendingPathComponent(name)) else { return }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            try? encoder.encode(report).write(to: destination, options: .atomic)
        }

        private static func inside(_ url: URL) -> URL? {
            guard let directory, let resolved = canonical(url), contains(directory, resolved) else { return nil }
            return resolved
        }

        private static var applicationSupport: [URL] {
            let shown = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            let home = getpwuid(getuid())?.pointee.pw_dir.map { URL(fileURLWithPath: String(cString: $0)) }
            let own = home.map { $0.appendingPathComponent("Library/Application Support", isDirectory: true) }
            return (shown + [own].compactMap { $0 }).compactMap(canonical)
        }

        private static func contains(_ parent: URL, _ child: URL) -> Bool {
            child.pathComponents.starts(with: parent.pathComponents)
        }

        private static func canonical(_ url: URL) -> URL? {
            var existing = url.absoluteURL.standardizedFileURL
            var missing: [String] = []
            while existing.pathComponents.count > 1,
                (try? FileManager.default.attributesOfItem(atPath: existing.path)) == nil
            {
                missing.insert(existing.lastPathComponent, at: 0)
                existing.deleteLastPathComponent()
            }
            guard let path = realpath(existing.path, nil) else { return nil }
            defer { free(path) }
            return missing.reduce(URL(fileURLWithPath: String(cString: path))) { $0.appendingPathComponent($1) }
        }
    }
#endif
