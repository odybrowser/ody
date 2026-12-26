import Foundation
import OdyApplication
import OdyDomain

@MainActor
struct LegacyTabRow {
    let model: WindowModel
    let tab: SidebarTab
    let space: UUID

    var state: TabRowState {
        let pinned = model.state.isPinned(tab.id)
        let url = model.liveURL(of: tab.id)
        let developer = model.developerMode.isEnabled(for: url)
        let shown = space == model.selectedSpaceID
        let current = model.selectedTabIDs[space] == tab.id
        let selected = current && (!shown || model.features.commandBar.bar?.destination != .newTab)
        let audio = model.audio(of: tab.id)
        var state = TabRowState(
            content: ContentID(tab.id), title: model.title(for: tab), savedTitle: tab.displayTitle)
        state.hasCustomTitle = tab.customTitle != nil
        state.icon = tab.icon
        state.subtitle =
            developer
            ? url?.host(percentEncoded: true).map { $0 + (url?.port.map { ":\($0)" } ?? "") }
            : model.liveSubtitle(of: tab, at: url)
        state.isPinned = pinned
        state.isCurrent = current
        state.isSelected = selected
        state.isMultiSelected = !selected && shown && model.multiSelectedItemIDs.contains(tab.id)
        state.closeControl = pinned && (current || model.leftAddress(tab) != nil) ? .keepsPinned : .archives
        state.hasPeek = model.peeks[tab.id] != nil
        state.isAudible = audio?.isAudible == true
        state.isMuted = audio?.isMuted == true
        state.isRecording = model.isRecording(tab)
        state.highlight =
            if model.isTabCapturing(tab) {
                .capturing
            } else if developer && (current || model.presentedTabIDs.contains(tab.id)) {
                .developer
            } else {
                nil
            }
        state.canShare = model.canShareThisTab(tab)
        state.isInShownSpace = shown
        state.allowsMenu = shown && model.library == nil && !model.coversWindow
        state.allowsCardMenu = model.library != nil
        state.wantsRename = shown && model.renamingItemID == tab.id
        return state
    }
}
