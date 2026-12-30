import AppKit
import OdyIdentity
import OdyLiveFolders

@MainActor
struct StoreLiveFolderMenu {
    let folders: StoreLiveFolders
    let folder: FolderID

    func make() -> NSMenu? {
        guard let live = folders.folder(folder) else { return nil }
        let options = NSMenu()
        options.autoenablesItems = false
        if live.error != nil {
            options.addItem(MenuActionItem("Failed to update"))
        } else if let date = live.lastFetch {
            options.addItem(MenuActionItem("Last fetch: " + date.formatted()))
        }
        let intervals = NSMenu()
        intervals.autoenablesItems = false
        for interval in LiveFolderFetchInterval.allCases {
            let item = MenuActionItem(interval.title) { [folders, folder] in
                folders.setFetchInterval(interval, in: folder)
            }
            item.state = live.fetchInterval == interval ? .on : .off
            intervals.addItem(item)
        }
        options.addItem(MenuActionItem("Fetch Interval", submenu: intervals))
        options.addItem(MenuActionItem("Refresh") { [folders, folder] in folders.refresh(folder, manual: true) })
        options.addItem(.separator())
        for filter in GitHubPullRequestFilter.allCases {
            let item = MenuActionItem(filter.title) { [folders, folder] in folders.toggle(filter, in: folder) }
            item.state = live.enabledFilters.contains(filter) ? .on : .off
            options.addItem(item)
        }
        let drafts = MenuActionItem("Include Draft Pull Requests") { [folders, folder] in
            folders.toggleDrafts(in: folder)
        }
        drafts.state = live.includesDrafts ? .on : .off
        options.addItem(drafts)
        let repositories = folders.repositories(in: folder)
        guard !repositories.isEmpty else { return options }
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        for name in repositories {
            let item = MenuActionItem(name) { [folders, folder] in folders.toggleRepository(name, in: folder) }
            item.state = live.includesRepository(name) ? .on : .off
            submenu.addItem(item)
        }
        submenu.addItem(.separator())
        submenu.addItem(MenuActionItem("This list is generated based on your currently active pull requests."))
        options.addItem(.separator())
        options.addItem(MenuActionItem("Repositories", submenu: submenu))
        return options
    }
}
