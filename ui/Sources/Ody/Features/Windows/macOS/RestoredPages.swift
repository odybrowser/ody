import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class RestoredPages {
    weak var scope: WindowScope?
    private var awaited: (context: ContextID, content: ContentID?)?

    var awaitsPage: Bool {
        guard let scope, let content = scope.selection.current, scope.pages.contents[content] == nil else {
            return false
        }
        return scope.pages.isCreating(content) || awaited?.content == content
    }

    func restore(_ saved: SavedWindow) {
        guard let scope else { return }
        let records = scope.records
        if let space = saved.shownSpace, records.spaces.contains(space) { scope.selection.show(space) }
        scope.state.restore(WindowLocalState(saved))
        let shown = scope.selection.shownSpace
        guard let context = records.context(of: shown) else { return scope.features.commandBar.open(.newTab) }
        let content = saved.selection[shown].flatMap { $0.focus ?? records.tab($0.tab)?.contents.ids.first }
        awaited = (context, content)
        if let content, RestoreWindowsPreference.restoresLastSession, records.isSelectable(content, in: shown),
            records.content(content)?.session != nil
        {
            scope.selection.choose(content, in: shown)
        }
    }

    func receive(_ restored: [RestoredPage], in context: ContextID) {
        guard let scope else { return restored.forEach { $0.page.drop() } }
        let records = scope.records
        let pages = scope.pages
        let matched = scope.app.storage.sessions.resolve(
            RestoreBatch(
                window: scope.id, context: context,
                sessions: restored.map { TabSessionID(rawValue: $0.lastSessionID) })
        ) { content in records.content(content) != nil && !pages.isHeld(content) }
        for (index, entry) in restored.enumerated() {
            guard let owner = matched[index], records.content(owner) != nil, !pages.isHeld(owner) else {
                entry.page.drop()
                continue
            }
            pages.install(entry.page, for: owner)
        }
        scope.app.capture()
        guard let awaited, awaited.context == context else { return }
        self.awaited = nil
        let selection = scope.selection
        if let content = awaited.content, let shownIn = selection.chosen.first(where: { $0.value == content })?.key {
            if pages.contents[content] != nil {
                guard shownIn == selection.shownSpace else { return }
                for shown in selection.presented {
                    scope.switching.markViewed(shown)
                    pages.ensure(shown)
                }
                return
            }
            if !pages.isCreating(content) { selection.choose(nil, in: shownIn) }
        }
        guard selection.current == nil, scope.features.commandBar.bar == nil else { return }
        if let content = awaited.content, pages.contents[content] != nil {
            scope.switching.select(content)
        } else {
            scope.features.commandBar.open(.newTab)
        }
    }
}
