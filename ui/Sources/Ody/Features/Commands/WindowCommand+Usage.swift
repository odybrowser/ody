import OdyAnalytics

extension WindowCommand {
    package var usage: UsageTrigger? {
        switch self {
        case .tabs(.select), .tabs(.selectNext), .tabs(.selectPrevious), .tabs(.selectLast), .panes(.focus),
            .panes(.focusNext), .panes(.focusPrevious):
            .shows
        case .navigation(.back), .navigation(.forward), .navigation(.reload), .navigation(.forceReload): .navigates
        case .tabs(.togglePin): .uses(.pinnedTabs)
        case .tabs(.toggleFavorite): .uses(.favorites)
        case .outline(.newFolder), .outline(.newFolderIn): .uses(.folders)
        case .spaces(.next), .spaces(.previous), .spaces(.show): .switchesSpace
        default: nil
        }
    }
}
