#if DEBUG
    import Foundation

    enum CandidateConfiguration {
        static var dataDirectory: URL? {
            guard AppEngine.environment("MODEL") == "candidate", let path = AppEngine.environment("DATA_DIRECTORY")
            else { return nil }
            let directory = canonical(URL(fileURLWithPath: path, isDirectory: true))
            return applicationSupport.contains { contains($0, directory) } ? nil : directory
        }

        static var rehearsalScript: URL? {
            guard let directory = dataDirectory, let path = AppEngine.environment("MODEL_REHEARSAL") else { return nil }
            let script = canonical(URL(fileURLWithPath: path, relativeTo: directory))
            return contains(directory, script) ? script : nil
        }

        private static var applicationSupport: [URL] {
            let shown = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            let home = getpwuid(getuid())?.pointee.pw_dir.map { URL(fileURLWithPath: String(cString: $0)) }
            let own = home.map { $0.appendingPathComponent("Library/Application Support", isDirectory: true) }
            return (shown + [own].compactMap { $0 }).map(canonical)
        }

        private static func contains(_ parent: URL, _ child: URL) -> Bool {
            child.pathComponents.starts(with: parent.pathComponents)
        }

        private static func canonical(_ url: URL) -> URL {
            var existing = url.absoluteURL.standardizedFileURL
            var missing: [String] = []
            while existing.pathComponents.count > 1, !FileManager.default.fileExists(atPath: existing.path) {
                missing.insert(existing.lastPathComponent, at: 0)
                existing.deleteLastPathComponent()
            }
            let path = try? existing.resourceValues(forKeys: [.canonicalPathKey]).canonicalPath
            let resolved = path.map { URL(fileURLWithPath: $0) } ?? existing.resolvingSymlinksInPath()
            return missing.reduce(resolved) { $0.appendingPathComponent($1) }
        }
    }
#endif
