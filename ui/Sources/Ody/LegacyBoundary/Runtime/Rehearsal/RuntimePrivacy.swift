#if DEBUG
    import Foundation
    import OdyDomain

    @MainActor
    struct RuntimePrivacy {
        private let open: Set<UUID>
        private let windows: Set<UUID>
        private let pages: Set<UUID>

        init(_ legacy: SidebarStore) {
            let runtime = legacy.runtime
            let models = legacy.windows
            let windows = Set(
                models.filter {
                    $0.sidebarContext == .incognito || runtime.kind(of: $0.windowID)?.isPrivate == true
                }.map(\.id))
            var pages = Set(
                runtime.index.pages.filter {
                    $0.value.context.isPrivate || windows.contains($0.value.window.rawValue)
                }.keys.map(\.rawValue))
            for model in models where windows.contains(model.id) {
                pages.formUnion(model.pages.values.map(\.id))
                pages.formUnion(model.peeks.values.map(\.id))
            }
            open = Set(models.map(\.id))
            self.windows = windows
            self.pages = pages
        }

        func hides(window: UUID) -> Bool { windows.contains(window) }
        func hides(page: UUID) -> Bool { pages.contains(page) }
        func name(page: UUID) -> String { hides(page: page) ? "a private page" : "page \(page)" }

        func shows(engineWindow: String) -> Bool {
            UUID(uuidString: engineWindow).map { open.contains($0) && !windows.contains($0) } ?? false
        }

        func redacted(_ engine: [String: String]) -> [String: String] {
            var shown: [String: String] = [:]
            var hidden = 0
            for (key, value) in engine {
                if key.hasPrefix("page ") {
                    let page = UUID(uuidString: String(key.dropFirst(5)))
                    guard let page, !hides(page: page), shows(engineWindow: value) else {
                        hidden += 1
                        continue
                    }
                } else if key.hasPrefix("active ") {
                    guard shows(engineWindow: String(key.dropFirst(7))) else { continue }
                }
                shown[key] = value
            }
            if hidden > 0 { shown["hiddenPages"] = "\(hidden)" }
            return shown
        }
    }
#endif
