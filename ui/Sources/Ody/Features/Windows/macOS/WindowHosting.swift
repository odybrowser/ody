import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class WindowHosting: WindowHost {
    typealias Engine = ODKEngine

    private unowned let scope: WindowScope

    init(scope: WindowScope) {
        self.scope = scope
    }

    func runtimeChanged() { scope.pages.refresh() }

    func claim(for context: ContextID) -> CreatedBrowser.ID? {
        guard let claimed = scope.claimed, claimed.profileID == context.profile.rawValue else { return nil }
        scope.claimed = nil
        return claimed.id
    }

    func received(_ event: BrowserEvent, in context: ContextID) {
        switch event {
        case .opened(let page, let isActive): scope.placement.place(page, isActive: isActive, in: context)
        case .restoredPages(let pages): scope.restored.receive(pages, in: context)
        }
    }

    func wants(_ content: ContentID, in context: ContextID) -> Bool {
        scope.records.key(of: content)?.context == context
    }

    func presents(_ content: ContentID) -> Bool { scope.selection.presented.contains(content) }

    func lists(_ content: ContentID) -> Bool { scope.records.space(of: content) != nil }

    func created(_ page: EnginePage, for content: ContentID, restored: Bool, requesters: [WindowID]) {
        guard let record = scope.records.content(content) else { return }
        if let context = scope.records.key(of: content)?.context {
            scope.app.storage.sessions.fallback(content, in: context)
        }
        if record.mute == .muted { page.page.isMuted = true }
        scope.pages.installed(page.page, content)
        let waiting = scope.features.navigation.waiting.created(content, requesters: requesters)
        if let url = waiting ?? (restored ? nil : record.address) { page.page.load(url) }
    }

    func received(_ event: PageEvent, from page: EnginePage, as role: PageRole) {
        scope.events.received(event, from: page.page)
    }

    func willGive(_ page: EnginePage, as role: PageRole) {
        if let content = role.content { scope.pages.keepFrame(of: page.page, for: content) }
    }

    func took(_ page: EnginePage, as role: PageRole, from source: WindowID) {
        guard let content = role.content else { return }
        scope.app.windows.scope(source)?.pages.forgot(content)
        scope.pages.placeholders[content] = nil
        scope.pages.installed(page.page, content)
        if let url = scope.features.navigation.waiting.took(content) { page.page.load(url) }
    }

    func kept(_ handle: ClosedPageSessionID, for content: ContentID, in context: ContextID) {
        scope.closed.adopt(handle, of: content, in: context)
    }

    func arrived(_ page: EnginePage, as role: PageRole, from source: WindowID) -> Bool {
        if let content = role.content, !lists(content), !adopt(content, from: source) { return false }
        took(page, as: role, from: source)
        return true
    }

    private func adopt(_ content: ContentID, from source: WindowID) -> Bool {
        guard let store = scope.records.store(holding: content), let tab = store.records.owner(of: content),
            tab.contents.ids.count == 1, case .ordinary(let space, _) = store.records.root(of: .tab(tab.id)),
            let list = store.ordinaryList(of: scope.id, showing: space),
            (try? store.commit(.moveItems([.tab(tab.id)], to: .container(list), at: 0))) != nil
        else { return false }
        let giver = scope.app.windows.scope(source)
        if giver?.selection.current == content { giver?.selection.choose(nil, in: space) }
        return true
    }

    func missed(_ page: EnginePage, for content: ContentID) {
        scope.features.navigation.waiting.forget(content)
        scope.pages.keepFrameLater(of: page.page, for: content)
    }

    func stranded(_ page: EnginePage) {
        let requests = scope.features.requests
        for dialog in requests.dialogs.pending(on: PageID(page.page.id)) {
            if case .beforeUnload = dialog.kind { requests.answer(dialog, accepting: false) }
        }
    }

    func membership() -> WindowMembership { scope.selection.membership }
}
