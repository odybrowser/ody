#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    struct RehearsalSnapshot: Encodable {
        struct Counts: Encodable {
            let spaces: Int
            let windows: Int
            let folders: Int
            let tabs: Int
            let contents: Int
            let archive: Int
        }

        struct Context: Encodable {
            let context: ContextID
            let revision: Revision
            let violation: InvariantViolation?
            let counts: Counts
            let spaces: [Space]?
            let windows: [WindowID]?
            let outlines: [WindowOutline]?
            let folders: [Folder]?
            let tabs: [Tab]?
            let archive: [ArchiveRecord]?
        }

        struct LibraryRow: Encodable {
            let id: UUID
            let title: String
            let address: String
            let source: String
        }

        struct Window: Encodable {
            let window: WindowID
            let library: [LibraryRow]
            let librarySpaces: [String]
            let closeGroups: [Int]
            let canUndo: Bool
            let canRedo: Bool
            let undoName: String?
        }

        let label: String
        let directory: [SpaceReference]
        let directoryViolations: [DirectoryViolation]
        let contexts: [Context]
        let windows: [Window]
        let legacyTabs: Int
        let legacyArchive: Int
    }

    extension RehearsalSnapshot {
        @MainActor
        init(label: String, model: CandidateModel, legacy: SidebarStore) {
            self.label = label
            directory = model.stores.directory.references
            directoryViolations = model.stores.directoryViolations()
            contexts = model.stores.stores.values.sorted { "\($0.context)" < "\($1.context)" }.map { Context($0) }
            windows = model.windows.sorted { "\($0.key)" < "\($1.key)" }.map {
                Window(window: $0.key, attached: $0.value)
            }
            legacyTabs = legacy.state.tabCount
            legacyArchive = legacy.state.archive.count
        }
    }

    extension RehearsalSnapshot.Context {
        @MainActor
        init(_ store: TabStore) {
            let records = store.records
            var violation: InvariantViolation?
            do throws(InvariantViolation) { try records.validate() } catch { violation = error }
            let counts = RehearsalSnapshot.Counts(
                spaces: records.spaces.count, windows: records.windows.count, folders: records.folders.count,
                tabs: records.tabs.count, contents: records.tabByContent.count, archive: records.archive.count)
            guard !store.context.isPrivate else {
                self.init(
                    context: store.context, revision: store.revision, violation: violation, counts: counts, spaces: nil,
                    windows: nil, outlines: nil, folders: nil, tabs: nil, archive: nil)
                return
            }
            let spaces = records.spaces.values.sorted { "\($0.id)" < "\($1.id)" }
            let windows = records.windows.sorted { "\($0)" < "\($1)" }
            self.init(
                context: store.context, revision: store.revision, violation: violation, counts: counts, spaces: spaces,
                windows: windows,
                outlines: spaces.flatMap { space in windows.compactMap { store.outline(of: space.id, in: $0) } },
                folders: records.folders.values.sorted { "\($0.id)" < "\($1.id)" },
                tabs: records.tabs.values.sorted { "\($0.id)" < "\($1.id)" }, archive: Array(records.archive))
        }
    }

    extension RehearsalSnapshot.Window {
        @MainActor
        init(window: WindowID, attached: CandidateWindow) {
            let isPrivate = attached.model?.style.surface == .incognito
            self.init(
                window: window,
                library: attached.archive.entries.map {
                    RehearsalSnapshot.LibraryRow(
                        id: $0.id, title: $0.title, address: $0.address, source: "\($0.source as Any)")
                },
                librarySpaces: attached.archive.spaces.map(\.name),
                closeGroups: attached.closed.openGroups.map(\.items.count), canUndo: attached.undo?.canUndo ?? false,
                canRedo: attached.undo?.canRedo ?? false,
                undoName: isPrivate ? nil : attached.undo?.undoActionName ?? "")
        }
    }
#endif
