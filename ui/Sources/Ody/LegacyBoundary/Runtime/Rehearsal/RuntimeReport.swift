#if DEBUG
    import AppKit
    import ODK
    import OdyApplication
    import OdyDomain

    struct RuntimeReport: Encodable {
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
        let privatePages: Int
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
            let privacy = RuntimePrivacy(legacy)
            let engine = AppEngine.engineControl?("state", [:])
            let held = runtime.index.pages.keys.sorted { "\($0)" < "\($1)" }
            self.label = label
            self.runtime = runtime.snapshot
            windows = legacy.windows.map {
                Window($0, kind: runtime.kind(of: $0.windowID), isPrivate: privacy.hides(window: $0.id))
            }
            pages = held.filter { !privacy.hides(page: $0.rawValue) }.compactMap { id in
                runtime.page(id).map {
                    Page(
                        page: id.rawValue, url: $0.page.url?.absoluteString, canGoBack: $0.page.canGoBack,
                        canGoForward: $0.page.canGoForward)
                }
            }
            privatePages = held.count { privacy.hides(page: $0.rawValue) }
            tabs = legacy.state.tabCount
            archive = legacy.state.archive.map(\.id)
            closeIntents = legacy.closing.count
            self.quit = Quit(
                phase: quit.phase, attempts: quit.attempts, leaveChecks: quit.leaveChecks, failures: quit.failures)
            self.engine = engine.map(privacy.redacted)
            checks = Self.checks(legacy: legacy, engine: engine, privacy: privacy)
        }
    }
#endif
