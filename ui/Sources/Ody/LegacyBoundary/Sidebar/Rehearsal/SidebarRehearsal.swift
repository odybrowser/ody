import OdyDomain

#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    @MainActor
    final class SidebarRehearsal {
        private let model: CandidateModel
        let legacy: SidebarStore
        private var orders: [String: [ItemID]] = [:]
        var commands: [UUID: StoreSidebarCommands] = [:]
        var passedOn = 0

        var stores: ContextStores { model.stores }

        init(model: CandidateModel, legacy: SidebarStore) {
            self.model = model
            self.legacy = legacy
        }

        struct Outcome {
            var report: SidebarReport?
            var favorites: FavoritesReport?
            var drag: DragReport?
            var bound: [String: String] = [:]
        }

        func perform(_ step: SidebarStep) async throws -> Outcome {
            switch step {
            case .sidebar(let label): return Outcome(report: report(label))
            case .favorites(let label, let probes):
                return Outcome(favorites: favorites(label, probes: probes ?? []))
            case .rowCommand(let window, let name, let id, let text):
                let open = try self.window(window)
                guard let command = Self.command(name, id: id, text: text, in: open.state) else {
                    throw RuntimeRehearsal.Failure("no row command \(name)")
                }
                open.sidebar.perform(command)
            case .newFolder(let window, let items, let title, let name):
                let open = try self.window(window)
                let made =
                    items.isEmpty
                    ? open.createFolder(in: open.selectedSpaceID, title: title ?? "")
                    : open.createFolder(wrapping: items, title: title ?? "", startEditing: false)
                guard let folder = made else { throw RuntimeRehearsal.Failure("no folder made") }
                return Outcome(bound: ["$\(name)": folder.uuidString])
            case .drag(let window, let item, let members, let favorite, let spot, let label):
                return Outcome(
                    drag: try await drag(
                        label, in: try self.window(window), item: item, members: members ?? [],
                        favorite: favorite ?? false, to: spot))
            case .release(let window, let label):
                return Outcome(drag: try await release(label, in: try self.window(window)))
            case .drop(let window, let items, let favorite, let spot, let stored, let label):
                return Outcome(
                    drag: try drop(
                        label, in: try self.window(window), items: items, favorite: favorite ?? false, at: spot,
                        stored: stored ?? false))
            case .storedCommand(let window, let name, let id, let text, let label):
                let open = try self.window(window)
                guard let command = Self.command(name, id: id, text: text, in: open.state) else {
                    throw RuntimeRehearsal.Failure("no stored command \(name)")
                }
                let before = passedOn
                let commands = storedCommands(for: open)
                commands.perform(command)
                var report = DragReport(label: label, isPrivate: RuntimePrivacy(legacy).hides(window: open.id))
                report.passedOn = passedOn != before
                report.history = [commands.history.undo, commands.history.redo]
                return Outcome(drag: report)
            }
            return Outcome()
        }

        private func window(_ id: UUID) throws -> WindowModel {
            guard let open = legacy.windows.first(where: { $0.id == id }) else {
                throw RuntimeRehearsal.Failure("no window \(id)")
            }
            return open
        }

        private static func command(_ name: String, id: UUID?, text: String?, in state: SidebarState) -> SidebarCommand?
        {
            guard let id else {
                return ["clearSelection": SidebarCommand.clearSelection, "undo": .undo, "redo": .redo][name]
            }
            switch name {
            case "deleteFolder": return .deleteFolders([FolderID(id)])
            case "newNestedFolder": return .newNestedFolder(FolderID(id))
            case "duplicateFolder": return .duplicateFolder(FolderID(id))
            case "archivePinned": return .archivePinned(ContentID(id))
            case "separateAll": return .separateAll(TabID(id))
            case "select": return .select(ContentID(id))
            case "selectSplit": return .selectSplit(TabID(id))
            case "close": return .close(ContentID(id))
            case "toggleMute": return .toggleMute(ContentID(id))
            case "renameTab": return .renameTab(ContentID(id), to: text ?? "")
            case "renameSplit": return .renameSplit(TabID(id), to: text ?? "")
            case "separate": return .separate(ContentID(id))
            case "flipOrientation": return .flipOrientation(TabID(id))
            case "toggleFolder": return .toggleFolder(FolderID(id))
            case "renameFolder": return .renameFolder(FolderID(id), to: text ?? "")
            case "toggleSelection": return .toggleSelection(LegacySidebarQueries.item(id, in: state))
            case "extendSelection": return .extendSelection(to: LegacySidebarQueries.item(id, in: state))
            default: return nil
            }
        }

        private func report(_ label: String) -> SidebarReport {
            let privacy = RuntimePrivacy(legacy)
            var checks: [String] = []
            let windows = legacy.windows.map { window in
                let hidden = privacy.hides(window: window.id)
                let stored = stored(for: window)
                var count = 0
                let spaces = window.state.spaces.map { space in
                    let id = SpaceID(space.id)
                    let outline = window.sidebar.outline(of: id)
                    let rows = rows(outline, in: id, from: window.sidebar.queries, window: window, into: &checks)
                    let kept = stored.outline(of: id)
                    let other = kept.map { self.rows($0, in: id, from: stored, window: window, into: &checks) }
                    let key = "\(window.id) \(space.id)"
                    let order = outline?.order ?? []
                    let moved = orders.updateValue(order, forKey: key).map { $0 != order } ?? false
                    count += rows.count
                    return SidebarReport.Space(
                        space: id, legacy: hidden ? [] : rows, stored: hidden ? nil : other,
                        sameOutline: other.map { $0.map(\.shape) == rows.map(\.shape) }, moved: moved)
                }
                return SidebarReport.Window(
                    window: window.id, isPrivate: hidden, shownSpace: hidden ? nil : window.sidebar.shownSpace,
                    picked: window.sidebar.selection.count, rows: count, spaces: spaces)
            }
            return SidebarReport(label: label, windows: windows, checks: checks)
        }

        func stored(for window: WindowModel) -> StoreSidebarQueries {
            let queries = StoreSidebarQueries(window: window.windowID, stores: model.stores)
            queries.membership = { [weak window] in
                window?.membership() ?? WindowMembership(shownSpace: nil, selection: [:])
            }
            let expanded = Set(window.expandedFolderIDs.map { FolderID($0) })
            queries.expanded = { expanded }
            let collapsed = Set(window.collapsedPinnedSpaces.map { SpaceID($0) })
            queries.collapsed = { collapsed }
            let picked = window.sidebar.selection
            queries.picked = { picked }
            return queries
        }

        private func rows(
            _ outline: SidebarOutline?, in space: SpaceID, from queries: any SidebarQueries, window: WindowModel,
            into checks: inout [String]
        ) -> [SidebarReport.Row] {
            guard let outline else { return [] }
            if Set(outline.order).count != outline.order.count {
                checks.append("window \(window.id) lists a row twice in space \(space)")
            }
            let rows = outline.rows.compactMap { row in
                SidebarReport.Row(row, in: space, from: queries) { content in
                    window.state.tree.tab(content.rawValue).flatMap(window.favicon) != nil
                }
            }
            if rows.count != outline.rows.count {
                checks.append("window \(window.id) lists a row with no state in space \(space)")
            }
            return rows
        }
    }
#endif
