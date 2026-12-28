import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyProfiles

@MainActor
final class StoreLittleHost: LittleHost {
    weak var scope: WindowScope?

    var entryPoint: LittleBrowserEntryPoint? { scope?.little?.session.entryPoint }
    var profile: ProfileID? { scope?.little?.profile }
    var hasSelection: Bool { scope?.selection.current != nil }
    var hasFrontPage: Bool { scope?.front.page != nil }

    var tipCount: Int {
        get { UserDefaults.standard.integer(forKey: LittleBrowserPreferences.tipCountKey) }
        set { UserDefaults.standard.set(newValue, forKey: LittleBrowserPreferences.tipCountKey) }
    }

    func destination(for profile: ProfileID) -> SpaceID? { scope?.app.littleDestination(for: profile) }

    func name(of space: SpaceID) -> String? {
        scope?.app.stores.store(owning: space)?.space(space)?.name
    }

    func moveSelection(to space: SpaceID) {
        guard let scope, let item = scope.selection.current.flatMap(scope.records.item(of:)) else { return }
        scope.moves.move([item], to: space)
    }
}

@MainActor
final class StoreLittleWindowHost: LittleWindowHost {
    private weak var scope: WindowScope?
    let surroundings: CommandBarSurroundings
    let pageHosts: PageHosts

    init(scope: WindowScope) {
        self.scope = scope
        surroundings = CommandBarSurroundings(scope)
        pageHosts = scope.app.pageHosts
    }

    var isPresented: Bool { scope?.little?.isPresented == true }
    var opensFromMenu: Bool { scope?.little?.session.entryPoint == .mainMenu }
    var profile: ProfileID? { scope?.little?.profile }

    var profileChoices: [ProfileEntry]? {
        guard let scope, scope.little?.showsProfileIndicators == true else { return nil }
        return scope.app.profiles.filter { scope.app.firstSpace(of: $0.id) != nil }
    }

    var downloads: [DownloadData] { scope?.little?.downloads ?? [] }

    func switchProfile(to profile: ProfileID) {
        guard let scope else { return }
        ProfilePrompts.confirmLittleSwitch(to: scope.app.name(of: profile), on: scope.window) { [weak scope] in
            scope?.setLittleProfile(profile)
        }
    }

    func openDownload(_ id: DownloadData.ID) { scope?.little?.open(id) }

    func closeDownload(_ id: DownloadData.ID) { scope?.little?.close(id) }
}

extension WindowScope {
    var littleShownPage: LittleShownPage? {
        guard let little, let page = pages.shown, let content = selection.current else { return nil }
        let opener = records.tab(holding: content)?.contents.first?.opener
        return LittleShownPage(
            entryURL: little.session.entryPoint.url, pageURL: page.url, canGoBack: page.canGoBack,
            wasOpenedByATab: opener.flatMap(records.content) != nil)
    }

    func setLittleProfile(_ profile: ProfileID) {
        let context = ContextID(profile: profile, mode: .regular)
        guard let little, little.profile != profile, let old = records.ownSpace,
            let source = records.store(owning: old), let record = source.space(old),
            let target = app.stores.store(context)
        else { return }
        features.commandBar.end()
        let current = selection.current
        let address = current.flatMap { links.address(of: $0) }
        let space = Space(id: .fresh(), name: record.name, scope: .window(id, .little))
        var edits: [TabEdit] = target.records.windows.contains(id) ? [] : [.recognizeWindow(id)]
        edits.append(.addSpace(space))
        let tab = address.map { opening.make(url: $0) }
        if let tab { edits.append(.insertTab(tab, into: .container(.ordinary(space.id, id)), at: 0)) }
        guard (try? target.commit(edits)) != nil else { return }
        if let current {
            peeks.drop(over: [current])
            pages.drop([current])
        }
        little.profile = profile
        selection.show(space.id)
        _ = try? source.commit(.retireWindow(id))
        if let content = tab?.contents.ids.first {
            state.created(content)
            switching.select(content)
        }
        little.listen(to: app.downloadEvents)
        pages.ensureBrowser(in: context)
        loadExtensions()
        features.extensions.shownProfileChanged()
        pages.ensurePresented()
        if let url = little.session.entryPoint.url {
            LittleBrowserPreferences.setPreferredProfile(profile.rawValue, for: url)
        }
    }
}
