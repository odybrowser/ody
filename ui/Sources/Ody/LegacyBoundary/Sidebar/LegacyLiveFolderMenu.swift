import AppKit
import OdyApplication

@MainActor
struct LegacyLiveFolderMenu {
    let model: WindowModel
    let folder: SidebarFolder

    func make() -> NSMenu? {
        guard let live = folder.gitHub else { return nil }
        let options = NSMenu()
        options.autoenablesItems = false
        if live.error != nil {
            options.addItem(MenuActionItem("Failed to update"))
        } else if let date = live.lastFetch {
            options.addItem(MenuActionItem("Last fetch: " + date.formatted()))
        }
        options.addItem(
            MenuActionItem("Refresh") { [model, folder] in model.refreshLiveFolder(folder.id, manual: true) })
        options.addItem(.separator())
        for filter in GitHubPullRequestFilter.allCases {
            let item = MenuActionItem(filter.title) { [model, folder] in
                model.toggleLiveFolderFilter(filter, in: folder.id)
            }
            item.state = live.enabledFilters.contains(filter) ? .on : .off
            options.addItem(item)
        }
        let repositories = model.state.liveFolderRepositories(in: folder.id)
        guard !repositories.isEmpty else { return options }
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        for name in repositories {
            let item = MenuActionItem(name) { [model, folder] in
                model.toggleLiveFolderRepository(name, in: folder.id)
            }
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
