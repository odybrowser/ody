import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyLiveFolders

@MainActor
final class SidebarRowFacts {
    private unowned let scope: WindowScope

    init(scope: WindowScope) {
        self.scope = scope
    }

    private var isOpen: Bool { scope.library.section == nil && !scope.front.coversWindow }

    func install() {
        let queries = scope.sidebarQueries
        queries.picked = { [picks = scope.picks] in picks.items }
        queries.expanded = { [state = scope.state] in state.local.expandedFolders }
        queries.collapsed = { [state = scope.state] in state.local.collapsedPinned }
        queries.invites = { !FavoritesHintPreferences.isDismissed(for: $0) }
        queries.refine = { [weak self] in self?.refine(&$0) }
        queries.refineFolder = { [weak self] in self?.refine(&$0) }
        queries.refineSplit = { [weak self] in self?.refine(&$0, in: $1) }
    }

    func favicon(of content: ContentID) -> NSImage? {
        scope.pages.live(content)?.favicon ?? scope.app.favicons.image(for: content)
    }

    func subtitle(of content: ContentID, at url: URL?) -> String? {
        guard let live = scope.records.tab(holding: content)?.liveLink, let url,
            let request = scope.app.liveFolders.request(for: content)
        else { return nil }
        let address = url.absoluteString
        guard address.hasPrefix(live.absoluteString) || address.hasSuffix("pr=" + live.lastPathComponent) else {
            return nil
        }
        return request.subtitle
    }

    private func refine(_ state: inout TabRowState) {
        let content = state.content
        let records = scope.records
        let page = scope.pages.live(content)
        let url = page?.url ?? records.content(content)?.address
        let developer = scope.app.developerMode.isEnabled(for: url)
        let shown = state.isInShownSpace
        let audio = scope.pageActions.audio(of: content)
        state.title = scope.saving.title(of: content)
        state.subtitle =
            developer
            ? url?.host(percentEncoded: true).map { $0 + (url?.port.map { ":\($0)" } ?? "") }
            : subtitle(of: content, at: url)
        state.isSelected =
            state.isCurrent && (!shown || scope.features.commandBar.bar?.destination != .newTab)
        state.isMultiSelected = !state.isSelected && state.isMultiSelected
        state.closeControl =
            state.isPinned && (state.isCurrent || scope.saving.leftAddress(of: content) != nil)
            ? .keepsPinned : .archives
        state.hasPeek = scope.peeks.page(over: content) != nil
        state.isAudible = audio?.isAudible == true
        state.isMuted = audio?.isMuted == true
        state.isRecording = page.map { $0.isCameraOn || $0.isMicrophoneOn } ?? false
        state.highlight =
            if page?.tabTraits.contains(.tabCapturing) == true {
                .capturing
            } else if developer && scope.selection.presented.contains(content) {
                .developer
            } else {
                nil
            }
        state.canShare = page?.canShareThisTab == true
        state.allowsMenu = shown && isOpen
        state.allowsCardMenu = scope.library.section != nil
        state.wantsRename = shown && scope.state.renaming == scope.records.item(of: content)
    }

    private func refine(_ state: inout FolderRowState) {
        let folder = state.folder
        let shown = state.allowsMenu
        let live = state.isManaged ? scope.app.liveFolders.folder(folder) : nil
        state.warning = live?.warning.map { .init(symbol: $0.symbol, message: $0.message) }
        state.allowsHover =
            shown && scope.library.section == nil && scope.features.spaces.creation == nil
            && scope.peeks.front == nil && !scope.front.coversWindow
        state.previews = scope.app.features.accounts.preferences.folders
        state.isEditing = scope.state.editingFolder == folder
        state.revealStart = scope.state.managedReveal.flatMap { $0.folder == folder ? $0.start : nil }
        state.allowsMenu = shown && isOpen
        state.allowsCardMenu = scope.library.section != nil
        state.allowsGrouping = scope.kind == .regular
    }

    private func refine(_ state: inout SplitRowState, in space: SpaceID) {
        state.panes = state.panes.map { .init(content: $0.content, title: scope.saving.title(of: $0.content)) }
        state.wantsRename = scope.state.renaming == .tab(state.tab) && space == scope.selection.shownSpace
        state.destinations = state.destinations.map {
            .init(space: $0.space, name: $0.name, isAllowed: scope.moves.canMove(.tab(state.tab), to: $0.space))
        }
    }
}

enum FavoritesHintPreferences {
    private static let key = "dismissedFavoritesHint"

    static func isDismissed(for profile: ProfileID) -> Bool {
        UserDefaults.standard.stringArray(forKey: key)?.contains(profile.rawValue.uuidString) ?? false
    }

    static func dismiss(for profile: ProfileID) {
        var dismissed = UserDefaults.standard.stringArray(forKey: key) ?? []
        guard !dismissed.contains(profile.rawValue.uuidString) else { return }
        dismissed.append(profile.rawValue.uuidString)
        UserDefaults.standard.set(dismissed, forKey: key)
    }
}
