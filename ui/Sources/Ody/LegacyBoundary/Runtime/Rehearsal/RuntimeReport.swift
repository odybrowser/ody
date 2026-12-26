#if DEBUG
    import AppKit
    import ODK
    import OdyApplication
    import OdyDomain

    struct RuntimeReport: Encodable {
        struct Window: Encodable {
            let window: UUID
            let kind: WindowKind?
            let space: UUID
            let profile: UUID?
            let selected: UUID?
            let presented: [UUID]
            let pages: [String: UUID]
            let peeks: [String: UUID]
            let placeholders: [UUID]
            let browsers: [UUID]
            let dialogs: [String: Int]
            let permissionRequests: [String: Int]
            let isVisible: Bool
            let canUndo: Bool
            let undoName: String
            let canRestoreLastClosed: Bool
        }

        struct Page: Encodable {
            let page: UUID
            let url: String?
            let canGoBack: Bool
            let canGoForward: Bool
        }

        struct Quit: Encodable {
            let phase: QuitPhase
            let attempts: Int
            let leaveChecks: Int
            let failures: [QuitFailure]
        }

        let label: String
        let runtime: RuntimeSnapshot
        let windows: [Window]
        let pages: [Page]
        let tabs: Int
        let archive: [UUID]
        let closeIntents: Int
        let quit: Quit
        let engine: [String: String]?
        let checks: [String]
    }

    extension RuntimeReport {
        @MainActor
        init(label: String, legacy: SidebarStore, quit: QuitCoordinator) {
            let runtime = legacy.runtime
            let engine = AppEngine.engineControl?("state", [:])
            self.label = label
            self.runtime = runtime.snapshot
            windows = legacy.windows.map { Window($0, kind: runtime.kind(of: $0.windowID)) }
            pages = runtime.index.pages.keys.sorted { "\($0)" < "\($1)" }.compactMap { id in
                runtime.page(id).map {
                    Page(
                        page: id.rawValue, url: $0.page.url?.absoluteString, canGoBack: $0.page.canGoBack,
                        canGoForward: $0.page.canGoForward)
                }
            }
            tabs = legacy.state.tabCount
            archive = legacy.state.archive.map(\.id)
            closeIntents = legacy.closing.count
            self.quit = Quit(
                phase: quit.phase, attempts: quit.attempts, leaveChecks: quit.leaveChecks, failures: quit.failures)
            self.engine = engine
            checks = Self.checks(legacy: legacy, engine: engine)
        }

        @MainActor
        private static func checks(legacy: SidebarStore, engine: [String: String]?) -> [String] {
            let runtime = legacy.runtime
            var found: [String] = []
            var shown: [UUID: Int] = [:]
            for window in legacy.windows {
                var held: [UUID: UUID] = [:]
                var previews: [UUID: UUID] = [:]
                for owner in runtime.owners(of: window.windowID) {
                    for (content, page) in owner.contents { held[content.rawValue] = page.id.rawValue }
                    for (anchor, page) in owner.peeks { previews[anchor.rawValue] = page.id.rawValue }
                }
                if window.pages.mapValues(\.id) != held { found.append("window \(window.id) shows other pages") }
                if window.peeks.mapValues(\.id) != previews { found.append("window \(window.id) shows other Peeks") }
                for tab in window.pages.keys { shown[tab, default: 0] += 1 }
            }
            for (tab, count) in shown where count > 1 { found.append("tab \(tab) has \(count) pages") }
            for page in legacy.closing.keys where runtime.index.pages[PageID(page)] == nil {
                found.append("close intent for the ended page \(page)")
            }
            let archived = legacy.state.archive.map(\.id)
            if Set(archived).count != archived.count { found.append("an Archive row is listed twice") }
            guard let engine else { return found.sorted() }
            var known: Set<UUID> = []
            for (page, binding) in runtime.index.pages {
                known.insert(page.rawValue)
                let window = engine["page \(page.rawValue.uuidString)"]
                if window == nil { found.append("the engine ended the held page \(page)") }
                if let window, window != binding.window.rawValue.uuidString {
                    found.append("the engine has page \(page) in another window")
                }
            }
            for key in engine.keys where key.hasPrefix("page ") {
                guard let page = UUID(uuidString: String(key.dropFirst(5))), !known.contains(page) else { continue }
                found.append("the engine page \(page) has no holder")
            }
            return found.sorted()
        }
    }

    extension RuntimeReport.Window {
        @MainActor
        init(_ model: WindowModel, kind: WindowKind?) {
            let undo = model.window?.undoManager
            self.init(
                window: model.id, kind: kind, space: model.selectedSpaceID, profile: model.shownProfileID,
                selected: model.selectedTabID, presented: model.presentedTabIDs,
                pages: Dictionary(uniqueKeysWithValues: model.pages.map { ($0.key.uuidString, $0.value.id) }),
                peeks: Dictionary(uniqueKeysWithValues: model.peeks.map { ($0.key.uuidString, $0.value.id) }),
                placeholders: model.placeholders.keys.sorted { $0.uuidString < $1.uuidString },
                browsers: model.browsers.keys.sorted { $0.uuidString < $1.uuidString },
                dialogs: Dictionary(uniqueKeysWithValues: model.dialogs.map { ($0.key.uuidString, $0.value.count) }),
                permissionRequests: Dictionary(
                    uniqueKeysWithValues: model.permissionRequests.map { ($0.key.uuidString, $0.value.count) }),
                isVisible: model.window?.isVisible ?? false, canUndo: undo?.canUndo ?? false,
                undoName: undo?.undoActionName ?? "", canRestoreLastClosed: model.canRestoreLastClosed)
        }
    }
#endif
