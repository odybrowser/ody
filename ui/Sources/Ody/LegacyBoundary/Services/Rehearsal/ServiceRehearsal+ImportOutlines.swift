#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    extension ServiceRehearsal {
        func legacyOutline() -> [String: String] {
            let state = legacy.state
            let engine = legacy.features.imports.engine
            func name(_ profile: UUID) -> String { engine.userVisibleName(of: profile) ?? "?" }
            func text(_ id: UUID) -> String {
                guard let item = state.tree[id] else { return "?" }
                let children = item.childIDs.map(text)
                switch item.kind {
                case .tab(let tab): return tab.customTitle ?? tab.title
                case .folder(let folder): return "\(folder.title){\(children.joined(separator: ", "))}"
                case .splitView(let data):
                    let shares = data.shares(of: item.childIDs).map { String(format: "%.2f", Double($0)) }
                    return "split(\(children.joined(separator: "|")); \(shares.joined(separator: "/"))"
                        + (data.layoutOrientation == .vertical ? "; vertical)" : ")")
                case .container: return children.joined(separator: ", ")
                }
            }
            var notes: [String: String] = [:]
            for (index, space) in state.spaces.enumerated() {
                notes["space \(index) \(space.name) @\(name(space.profileID))"] =
                    "pinned[\(space.pinnedRootID.map(text) ?? "")] unpinned[\(text(space.unpinnedRootID))]"
                    + (space.importedFrom.map { " from \($0)" } ?? "")
            }
            for profile in state.profiles {
                notes["favorites @\(name(profile.id))"] = text(profile.favoritesRootID)
            }
            return notes
        }

        func translate(into window: UUID?) throws -> [String: String] {
            guard let window else { throw Failure("the step needs a window") }
            var destinations: [UUID: UUID] = [:]
            for profile in plan.selectedProfiles {
                guard let destination = profile.destination else { throw Failure("route every profile first") }
                destinations[profile.id] = destination
            }
            guard let placement = plan.placement(destinations: destinations) else { throw Failure("nothing chosen") }
            let translation = ImportTranslation(window: WindowID(window), stores: model.stores)
            let steps = translation.steps(for: placement)
            try ImportTranslation.apply(steps, to: model.stores)
            var notes: [String: String] = [:]
            let engine = legacy.features.imports.engine
            for case .addSpace(let space, let context) in steps {
                guard let records = model.stores.store(context)?.records else { continue }
                func text(_ item: ItemID) -> String {
                    switch item {
                    case .folder(let id):
                        let children = records.items(in: .folder(id)).map(text).joined(separator: ", ")
                        return "\(records.folders[id]?.title ?? "?"){\(children)}"
                    case .tab(let id):
                        guard let tab = records.tabs[id] else { return "?" }
                        guard tab.isSplit else { return tab.customTitle ?? tab.contents.first?.title ?? "" }
                        let shares = tab.shares.map { String(format: "%.2f", $0) }.joined(separator: "/")
                        return "split(\(tab.contents.map(\.title).joined(separator: "|")); \(shares)"
                            + (tab.layout?.orientation == .vertical ? "; vertical)" : ")")
                    }
                }
                func list(_ key: ContainerKey) -> String {
                    records.items(in: .container(key)).map(text).joined(separator: ", ")
                }
                let profile = engine.userVisibleName(of: context.profile.rawValue) ?? "?"
                notes["\(records.spaces[space.id]?.name ?? "?") @\(profile)"] =
                    "pinned[\(list(.pinned(space.id)))] ordinary[\(list(.ordinary(space.id, WindowID(window))))] "
                    + "favorites[\(list(.favorites(space.id)))]"
            }
            notes["directory"] = "\(model.stores.directory.references.count)"
            return notes
        }
    }
#endif
