#if DEBUG
    import Foundation

    enum CandidateConfiguration {
        static var dataDirectory: URL? {
            guard AppEngine.environment("MODEL") == "candidate", let path = AppEngine.environment("DATA_DIRECTORY"),
                let directory = canonical(URL(fileURLWithPath: path, isDirectory: true))
            else { return nil }
            return applicationSupport.contains { contains($0, directory) } ? nil : directory
        }

        static var rehearsalScript: URL? {
            guard let directory = dataDirectory, let path = AppEngine.environment("MODEL_REHEARSAL") else { return nil }
            return inside(URL(fileURLWithPath: path, relativeTo: directory))
        }

        static func inside(_ url: URL) -> URL? {
            guard let directory = dataDirectory, let resolved = canonical(url), contains(directory, resolved)
            else { return nil }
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
