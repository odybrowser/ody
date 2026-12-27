#if DEBUG
    import AppKit
    import ODK
    import OdyApplication
    import OdyDomain

    extension ShellRehearsal {
        func features(_ step: ShellStep) async throws -> [String: String] {
            switch step {
            case .liveFolder(let window, let action, let pulls):
                return try liveFolder(action, pulls: pulls ?? [], in: try scope(window))
            case .transfer(let window, let tab, let name, let favorites):
                let scope = try scope(window)
                let content = try content(tab, in: scope)
                let space = try space(name)
                guard let source = scope.records.store(holding: content), let tab = source.owner(of: content),
                    let destination = scope.kind == .regular ? scope : scope.others.regular(space)
                else { throw Failure("no transfer source") }
                let container: ContainerKey = favorites == true ? .favorites(space) : .ordinary(space, destination.id)
                scope.moves.transfer([tab], from: source, to: container, of: destination)
            case .tearOff(let window, let tab):
                let scope = try scope(window)
                scope.others.tearOff(try content(tab, in: scope))
            case .deleteProfile(let name):
                guard let profile = app.profiles.first(where: { $0.name == name }) else {
                    throw Failure("no profile \(name)")
                }
                return ["removed": "\(app.removeProfile(profile.id))"]
            case .imports(let action, let file, let space, let index, let name):
                return try await imports(action, file: file, space: space, index: index, name: name)
            default: return try storage(step)
            }
            return [:]
        }

        func resolved(_ arguments: [String: String]) throws -> [String: String] {
            var result = arguments
            guard let scope = try arguments["window"].flatMap(Int.init).map(scope) else { return result }
            result["window"] = scope.id.rawValue.uuidString
            let space = try arguments["space"].map(space) ?? scope.selection.shownSpace
            result["profile"] = scope.records.profile(of: space)?.rawValue.uuidString
            if let tab = arguments["tab"] {
                result["page"] = scope.pages.contents[try content(tab, in: scope)]?.id.uuidString
            }
            if let tabs = arguments["tabs"] {
                result["sessions"] = try tabs.split(separator: ",").compactMap { tab in
                    scope.records.content(try content(String(tab), in: scope))?.session.map { "\($0.session.rawValue)" }
                }
                .joined(separator: ",")
            }
            return result
        }

        private func liveFolder(_ action: String, pulls: [GitHubPullRequest], in scope: WindowScope) throws
            -> [String: String]
        {
            let shown = scope.selection.shownSpace
            let live = app.liveFolders
            if action == "create" {
                scope.folders.toggleManaged(in: shown)
                return ["created": "\(scope.folders.hasManaged(in: shown))"]
            }
            guard let folder = scope.folders.managed(in: shown) else { throw Failure("no Live Folder") }
            switch action {
            case "fetched": live.apply(.success(pulls), to: folder.rawValue, at: Date())
            case "failed": live.apply(.failure(.unavailable), to: folder.rawValue, at: Date())
            case "hideRepository":
                for name in live.repositories(in: folder).prefix(1) { live.toggleRepository(name, in: folder) }
            case "filter": live.toggle(.createdByMe, in: folder)
            default: throw Failure("no Live Folder action \(action)")
            }
            let status = live.folder(folder)
            return [
                "rows": "\(live.rows(in: folder).count)", "error": "\(String(describing: status?.error))",
                "fetched": "\(status?.fetchedRequests?.count ?? -1)", "hidden": "\(status?.hidden.count ?? 0)",
            ]
        }
    }
#endif
