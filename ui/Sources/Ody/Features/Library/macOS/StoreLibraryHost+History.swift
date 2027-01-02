import AppKit
import ODK
import OdyApplication

extension StoreLibraryHost: LibraryHistory {
    var historySource: HistorySource { scope?.app.home.historySource ?? .history }

    var profile: UUID? {
        guard let scope, !scope.kind.isPrivate else { return nil }
        return scope.shownProfile?.rawValue
    }

    func visits(in profile: UUID, matching search: String, limit: Int) async -> [VisitEntry] {
        guard let scope, self.profile == profile else { return [] }
        let entries = await scope.app.engine.browserContext(id: profile).history(matching: search, maxResults: limit)
        guard self.profile == profile else { return [] }
        return entries.map { VisitEntry(url: $0.url, title: $0.title, visitedAt: $0.visitTime) }
    }

    func icon(forVisitTo url: URL) async -> NSImage? {
        guard let scope, let profile else { return nil }
        return await scope.app.engine.browserContext(id: profile).favicon(forPageAt: url)
    }

    func show(_ source: HistorySource) {
        guard let scope, scope.app.home.historySource != source else { return }
        for window in scope.app.windows.all { window.peeks.closeArchived() }
        scope.app.home.historySource = source
    }

    func open(_ visit: URL) {
        guard let scope, profile != nil else { return }
        scope.library.exit()
        scope.opening.newTab(visit)
    }
}
