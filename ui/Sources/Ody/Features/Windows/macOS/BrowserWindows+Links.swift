import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyLinkRouting

extension BrowserWindows {
    func openExternal(_ links: [URL]) {
        let router = app.router
        for url in links where router.opensExternalLinkInLittle(url) {
            openLittle(
                .externalLink(url), profile: LittleBrowserPreferences.preferredProfile(for: url).map(ProfileID.init))
        }
        let routed = links.filter { !router.opensExternalLinkInLittle($0) }
        guard !routed.isEmpty, let front = frontRegular ?? openRegular(WindowRequest(isEmpty: true)) else { return }
        for url in routed {
            front.opening.openRouted(url, in: app.routedSpace(for: url, recent: front.selection.shownSpace))
        }
        front.bringToFront()
    }

    func openIncognito(_ url: URL, profile: ProfileID) {
        guard !incognitoDisabled else { return }
        let scope =
            controllers.last { $0.scope.kind == .incognito }?.scope
            ?? open(WindowRequest(kind: .incognito, profile: profile, isEmpty: true))
        scope?.bringToFront()
        scope?.opening.newTab(url)
    }

    func open(_ url: URL, from source: WindowScope) {
        if source.kind == .incognito {
            let request = WindowRequest(kind: .incognito, profile: source.shownProfile, source: source, isEmpty: true)
            open(request)?.opening.newTab(url)
        } else {
            let regular = source.kind == .regular ? source : frontRegular
            let request = WindowRequest(space: regular?.selection.shownSpace, source: source, isEmpty: true)
            open(request)?.opening.newTab(url)
        }
    }

    func regular(for space: SpaceID) -> WindowScope? {
        let regular = front.filter { $0.kind == .regular }
        return regular.first { $0.selection.shownSpace == space } ?? regular.first
            ?? openRegular(WindowRequest(space: space, isEmpty: true))
    }

    func tearOff(_ content: ContentID, from source: WindowScope) {
        let records = source.records
        let request = WindowRequest(space: records.space(of: content), source: source, isEmpty: true)
        guard let scope = open(request) else { return }
        if let store = records.store(holding: content), let tab = store.records.owner(of: content),
            case .ordinary(let space, _) = store.records.root(of: .tab(tab.id))
        {
            for moved in tab.contents.ids {
                guard let key = records.key(of: moved) else { continue }
                app.runtime.ensure(key, for: scope.id, keepingFrame: false)
            }
            let list = ParentID.container(.ordinary(space, scope.id))
            guard (try? store.commit(.moveItems([.tab(tab.id)], to: list, at: 0))) != nil else { return }
            if source.selection.current == content { source.selection.choose(nil, in: space) }
        }
        scope.switching.select(content)
    }

    @discardableResult
    func openLittle(
        _ entryPoint: LittleBrowserEntryPoint, profile: ProfileID?, claiming created: CreatedBrowser? = nil
    ) -> WindowScope? {
        let session = LittleBrowserSession(entryPoint: entryPoint)
        let little = frontLittle
        let standard = front.first { $0.kind == .regular || $0.kind == .standalone }
        let known = app.regularProfiles
        let opening = LittleOpening(
            entryPoint, claimsEngineWindow: created != nil,
            frontToBack: little.map { LittleOpening.Open(window: $0.id, shown: $0.littleShownPage) },
            profiles: LittleOpening.Profiles(
                requested: profile.flatMap { known.contains($0) ? $0 : nil },
                ofFrontStandardWindow: standard?.shownProfile,
                firstInEngine: app.engine.allProfiles().first.map(ProfileID.init),
                fallback: ProfileID(BrowserProfile.initialID)))
        switch opening {
        case .reuse(let window):
            guard let open = little.first(where: { $0.id == window }), let url = entryPoint.url else {
                fatalError("a reused Little window is one of the open ones, for a link")
            }
            open.opening.newTab(url, opener: open.selection.current)
            open.little?.session = session
            open.features.little.showTipIfDue()
            open.bringToFront()
            return open
        case .create(let profile, let isPresented):
            let used = Set(app.stores.directory.references.map(\.context.profile))
            let state = LittleWindowState(session: session, profile: profile, showsProfileIndicators: used.count > 1)
            state.isPresented = isPresented
            let request = WindowRequest(
                kind: .little, profile: profile, isEmpty: isPresented, claiming: created, little: state)
            let scope = open(request)
            if let url = entryPoint.url { scope?.opening.newTab(url) }
            return scope
        }
    }
}
