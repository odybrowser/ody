#if DEBUG
    import Foundation
    import ODK
    import OdyApplication
    import OdyDomain

    extension ServiceRehearsal {
        func imports(
            _ action: String, file: String?, window: UUID?, profile: UUID?, index: Int?, name: String?
        ) async throws -> Outcome {
            let imports = legacy.features.imports
            var outcome = Outcome()
            switch action {
            case "read":
                plan = try await ArcImport.read(try self.file(file))
                plan.prepare(existing: imports.destinations, imported: imports.importedSpaces)
                outcome.notes = [
                    "profiles": plan.profiles.map { "\($0.name)→\($0.newName)" }.joined(separator: ", "),
                    "spaces": plan.spaces.map { (plan.selected.contains($0.id) ? "+" : "-") + $0.name }
                        .joined(separator: ", "),
                    "tabs": "\(plan.tabCount)", "skipped": "\(plan.skipped)",
                    "problem": plan.problem(existing: imports.destinations) ?? "none",
                ]
            case "selectAll": plan.selected = Set(plan.spaces.map(\.id))
            case "route":
                guard let index, plan.profiles.indices.contains(index) else { throw Failure("no profile at index") }
                plan.profiles[index].destination = profile
                if let name { plan.profiles[index].newName = name }
                outcome.notes["problem"] = plan.problem(existing: imports.destinations) ?? "none"
            case "apply":
                let result = try await imports.apply(plan)
                arcResult = result
                outcome.notes = ["history": "\(result.history.count)", "firstSpace": "\(result.firstSpace != nil)"]
            case "reserve":
                let id = UUID()
                try imports.profiles.reserve([id])
                outcome.notes["created"] =
                    "\(await imports.engine.createBrowserContext(id: id, userVisibleName: name ?? "Interrupted"))"
                outcome.bound["$" + (name ?? "reserved")] = id.uuidString
            case "source":
                let source = ImportSourceProfile(
                    name: name ?? "Synthetic", browser: .chrome, path: try self.file(file),
                    supportedCategories: [.bookmarks, .recentHistory, .notRecentHistory])
                var request = SourceImport(source: source, destination: profile)
                if profile == nil { request.newName = name ?? "Synthetic" }
                var shown: UUID?
                let space = window.flatMap { id in legacy.windows.first { $0.id == id }?.selectedSpaceID }
                let result = try await imports.apply(request, currentSpace: space) { shown = $0 }
                sourceResult = result
                outcome.notes = describe(result)
                outcome.notes["shown"] = "\(shown != nil)"
                outcome.bound["$" + (name ?? "imported")] = result.destination.uuidString
            case "retry":
                guard let previous = sourceResult else { throw Failure("no source import to retry") }
                let result = await imports.retry(previous)
                sourceResult = result
                outcome.notes = describe(result)
            case "resume":
                let result = await imports.importHistory(of: ArcImportResult(history: imports.history.pending))
                outcome.notes = ["owed": "\(result.history.count)", "added": "\(result.addedHistory)"]
            case "resumeSource":
                for job in imports.history.pending {
                    guard let source = job.profile, imports.accepts(job.destination) else { continue }
                    let ended = await imports.history.run(
                        job.categories, from: source, to: job.destination, job: job, engine: imports.engine)
                    outcome.notes[job.name] =
                        "finished=\(ended.finished.rawValue) unreadable=\(ended.unreadable.rawValue)"
                }
            case "pin":
                guard let result = sourceResult else { throw Failure("no source import to pin from") }
                outcome.notes["pinned"] = "\(await imports.pin(Set(result.bookmarks.flatMap(\.ids)), of: result))"
            case "pending":
                outcome.notes = [
                    "reservedProfiles": "\(imports.profiles.pending.count)",
                    "historyJobs": imports.history.pending.map {
                        "\($0.name):\($0.categories.rawValue)" + ($0.awaitingSpace == nil ? "" : ":awaitingSpace")
                    }.joined(separator: ", "),
                    "engineProfiles": imports.engine.allProfiles().compactMap { imports.engine.userVisibleName(of: $0) }
                        .sorted().joined(separator: ", "),
                    "destinations": imports.destinations.map(\.name).sorted().joined(separator: ", "),
                ]
            case "outline": outcome.notes = legacyOutline()
            case "translate": outcome.notes = try translate(into: window)
            default: throw Failure("unknown imports action \(action)")
            }
            return outcome
        }

        private func describe(_ result: SourceImport.Result) -> [String: String] {
            [
                "status": "\(result.status)", "failed": "\(result.failed.rawValue)",
                "unreadable": "\(result.unreadable.rawValue)", "folder": result.folder,
                "bookmarks": result.bookmarks.map(Self.text).joined(separator: ", "),
            ]
        }

        static func text(_ node: ImportedNode) -> String {
            switch node.kind {
            case .tab(let tab): tab.customTitle ?? tab.title
            case .folder(let title, _): "\(title){\(node.children.map(text).joined(separator: ", "))}"
            case .split: "split(\(node.children.map(text).joined(separator: "|")))"
            }
        }
    }
#endif
