import OdyAnalytics

extension SidebarCommand {
    package var usage: UsageSignal? {
        switch self {
        case .selectSplit, .show: .activity
        case .toggleFolder, .newNestedFolder, .wrapInFolder: .feature(.folders)
        case .showSpace, .pageSpace: .feature(.spaces)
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
