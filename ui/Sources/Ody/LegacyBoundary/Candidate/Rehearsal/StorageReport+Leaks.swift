#if DEBUG
    import Foundation
    import OdyDomain

    extension StorageReport {
        static func files(under root: URL) -> [String] {
            let found = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey])
            var names: [String] = []
            while let url = found?.nextObject() as? URL {
                guard (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }
                names.append(String(url.path.dropFirst(root.path.count + 1)))
            }
            return names.sorted()
        }

        @MainActor
        static func privateIdentifiers(_ model: CandidateModel) -> [String] {
            var identifiers: [String] = []
            for store in model.stores.stores.values where store.context.isPrivate {
                identifiers += store.records.windows.map { "\($0)" }
                identifiers += store.records.spaces.keys.map { "\($0)" }
                identifiers += store.records.tabs.keys.map { "\($0)" }
                identifiers += store.records.tabByContent.keys.map { "\($0)" }
            }
            return identifiers
        }

        static func leaks(of identifiers: [String], under root: URL, files: [String]) -> Int {
            guard !identifiers.isEmpty else { return 0 }
            var leaks = 0
            for name in files {
                guard let data = try? Data(contentsOf: root.appendingPathComponent(name)) else { continue }
                leaks += identifiers.count { data.range(of: Data($0.utf8)) != nil }
            }
            return leaks
        }
    }
#endif
