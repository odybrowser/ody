import OdyAnalytics

extension WindowCommand {
    package var usage: UsageSignal? {
        switch self {
        case .tabs(.select), .tabs(.selectNext), .tabs(.selectPrevious), .tabs(.selectLast), .tabs(.cycleRecent),
            .panes(.focus), .panes(.focusNext), .panes(.focusPrevious), .navigation(.back), .navigation(.forward),
            .navigation(.reload), .navigation(.forceReload):
            .activity
        case .tabs(.togglePin): .feature(.pinnedTabs)
        case .tabs(.toggleFavorite): .feature(.favorites)
        case .outline(.newFolder), .outline(.newFolderIn): .feature(.folders)
        case .spaces(.next), .spaces(.previous), .spaces(.show): .feature(.spaces)
        default: nil
        }
    }
}
