import OdyAnalytics

extension SidebarCommand {
    package var usage: UsageTrigger? {
        switch self {
        case .select, .selectSplit, .show: .shows
        case .toggleFolder, .newNestedFolder, .wrapInFolder: .uses(.folders)
        case .showSpace, .pageSpace: .switchesSpace
        default: nil
        }
    }
}

extension DropPlacement {
    package var usage: UsageSignal? {
        switch self {
        case .favorites: .feature(.favorites)
        case .list(.pinned, _): .feature(.pinnedTabs)
        case .list(.folder, _), .into: .feature(.folders)
        case .join, .panes: .feature(.splitView)
        case .list(.ordinary, _): nil
        }
    }
}
