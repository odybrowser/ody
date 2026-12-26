#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    extension RuntimeReport {
        @MainActor
        static func checks(legacy: SidebarStore, engine: [String: String]?, privacy: RuntimePrivacy) -> [String] {
            let runtime = legacy.runtime
            var found: [String] = []
            var shown: [UUID: Int] = [:]
            var hidden: Set<UUID> = []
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
                if privacy.hides(window: window.id) { hidden.formUnion(window.pages.keys) }
            }
            for (tab, count) in shown where count > 1 {
                found.append("\(hidden.contains(tab) ? "a private tab" : "tab \(tab)") has \(count) pages")
            }
            for page in legacy.closing.keys where runtime.index.pages[PageID(page)] == nil {
                found.append("a close intent names an ended page")
            }
            let archived = legacy.state.archive.map(\.id)
            if Set(archived).count != archived.count { found.append("an Archive row is listed twice") }
            guard let engine else { return found.sorted() }
            var known: Set<UUID> = []
            for (page, binding) in runtime.index.pages {
                known.insert(page.rawValue)
                let named = privacy.name(page: page.rawValue)
                let window = engine["page \(page.rawValue.uuidString)"]
                if window == nil { found.append("the engine ended the held \(named)") }
                if let window, window != binding.window.rawValue.uuidString {
                    found.append("the engine has \(named) in another window")
                }
            }
            for (key, window) in engine where key.hasPrefix("page ") {
                guard let page = UUID(uuidString: String(key.dropFirst(5))), !known.contains(page) else { continue }
                let named = privacy.shows(engineWindow: window) ? "page \(page)" : "a page"
                found.append("the engine holds \(named) with no holder")
            }
            return found.sorted()
        }
    }
#endif
