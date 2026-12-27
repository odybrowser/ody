#if DEBUG
    import Foundation
    import ODK
    import OdyApplication
    import OdyDomain

    extension ShellRehearsal {
        func imports(
            _ action: String, file: String?, space: String?, index: Int?, name: String?
        ) async throws -> [String: String] {
            let imports = app.features.imports
            let profile = try space.map { try self.space($0) }.flatMap { app.stores.directory.context(of: $0) }?
                .profile.rawValue
            switch action {
            case "read":
                plan = try await ArcImport.read(try self.file(file))
                plan.prepare(existing: imports.destinations, imported: imports.importedSpaces)
                return [
                    "profiles": plan.profiles.map { "\($0.name)→\($0.newName)" }.joined(separator: ", "),
                    "spaces": plan.spaces.map { (plan.selected.contains($0.id) ? "+" : "-") + $0.name }
                        .joined(separator: ", "),
                    "tabs": "\(plan.tabCount)", "skipped": "\(plan.skipped)",
                    "problem": plan.problem(existing: imports.destinations) ?? "none",
                ]
            case "selectAll":
                plan.selected = Set(plan.spaces.map(\.id))
                return [:]
            case "route":
                guard let index, plan.profiles.indices.contains(index) else { throw Failure("no profile at index") }
                plan.profiles[index].destination = profile
                if let name { plan.profiles[index].newName = name }
                return ["problem": plan.problem(existing: imports.destinations) ?? "none"]
            case "apply":
                let result = try await imports.apply(plan)
                return ["history": "\(result.history.count)", "firstSpace": "\(result.firstSpace != nil)"]
            case "source":
                let source = ImportSourceProfile(
                    name: name ?? "Synthetic", browser: .chrome, path: try self.file(file),
                    supportedCategories: [.bookmarks, .recentHistory, .notRecentHistory])
                var request = SourceImport(source: source, destination: profile)
                if profile == nil { request.newName = name ?? "Synthetic" }
                var shown: UUID?
                let current = try space.map { try self.space($0).rawValue }
                let result = try await imports.apply(request, currentSpace: current) { shown = $0 }
                let pinned = await imports.pin(Set(result.bookmarks.flatMap(\.ids)), of: result)
                return [
                    "status": "\(result.status)", "failed": "\(result.failed.rawValue)", "folder": result.folder,
                    "bookmarks": "\(result.bookmarks.count)", "shown": "\(shown != nil)", "pinned": "\(pinned)",
                ]
            case "pending":
                return [
                    "reservedProfiles": "\(imports.profiles.pending.count)",
                    "historyJobs": "\(imports.history.pending.count)",
                    "imported": imports.importedSpaces.sorted().joined(separator: ", "),
                    "destinations": imports.destinations.map(\.name).sorted().joined(separator: ", "),
                ]
            default: throw Failure("unknown imports action \(action)")
            }
        }

        private func file(_ path: String?) throws -> URL {
            guard let path else { throw Failure("the step needs a file") }
            return AppEngine.dataDirectory.appendingPathComponent(path)
        }
    }
#endif
