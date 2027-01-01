import AppKit
import OdyIdentity
import OdyLiveFolders

@MainActor
struct StoreLiveFolderMenu {
    let folders: StoreLiveFolders
    let folder: FolderID
    var editFeed: () -> Void = {}

    func make() -> NSMenu? {
        guard let live = folders.folder(folder) else { return nil }
        let options = NSMenu(title: live.source.title)
        options.autoenablesItems = false
        if live.error != nil {
            options.addItem(MenuActionItem("Failed to update"))
        } else if let date = live.lastFetch {
            options.addItem(MenuActionItem("Last fetch: " + date.formatted()))
        }
        let intervals = LiveFolderFetchInterval.allCases.map { interval in
            choice(interval.title, isOn: live.fetchInterval == interval) { [folders, folder] in
                folders.setFetchInterval(interval, in: folder)
            }
        }
        options.addItem(MenuActionItem("Fetch Interval", submenu: submenu(intervals)))
        options.addItem(MenuActionItem("Refresh") { [folders, folder] in folders.refresh(folder, manual: true) })
        options.addItem(.separator())
        switch live.source {
        case .gitHubPullRequests:
            for filter in GitHubPullRequestFilter.allCases {
                options.addItem(
                    choice(filter.title, isOn: live.enabledFilters.contains(filter)) { [folders, folder] in
                        folders.toggle(filter, in: folder)
                    })
            }
            options.addItem(
                choice("Include Draft Pull Requests", isOn: live.includesDrafts) { [folders, folder] in
                    folders.toggleDrafts(in: folder)
                })
            addRepositories(to: options, for: live, naming: "pull requests")
        case .gitHubIssues:
            for filter in GitHubIssueFilter.allCases {
                options.addItem(
                    choice(filter.title, isOn: live.issueFilters.contains(filter)) { [folders, folder] in
                        folders.toggle(filter, in: folder)
                    })
            }
            addRepositories(to: options, for: live, naming: "issues")
        case .feed:
            options.addItem(MenuActionItem("Edit Feed URL…", editFeed))
            let limits = FeedItemLimit.allCases.map { limit in
                choice(limit.title, isOn: live.itemLimit == limit) { [folders, folder] in
                    folders.setItemLimit(limit, in: folder)
                }
            }
            options.addItem(MenuActionItem("Item Limit", submenu: submenu(limits)))
            var ages = FeedAge.allCases.map { age in
                choice(age.title, isOn: live.maxAge == age) { [folders, folder] in folders.setMaxAge(age, in: folder) }
            }
            ages.insert(.separator(), at: 1)
            options.addItem(MenuActionItem("Time Range", submenu: submenu(ages)))
        }
        return options
    }

    private func addRepositories(to options: NSMenu, for live: LiveFolder, naming items: String) {
        let repositories = folders.repositories(in: folder)
        guard !repositories.isEmpty else { return }
        var names: [NSMenuItem] = repositories.map { name in
            choice(name, isOn: live.includesRepository(name)) { [folders, folder] in
                folders.toggleRepository(name, in: folder)
            }
        }
        names.append(.separator())
        names.append(MenuActionItem("This list is generated based on your currently active \(items)."))
        options.addItem(.separator())
        options.addItem(MenuActionItem("Repositories", submenu: submenu(names)))
    }

    private func choice(_ title: String, isOn: Bool, _ action: @escaping () -> Void) -> NSMenuItem {
        let item = MenuActionItem(title, action)
        item.state = isOn ? .on : .off
        return item
    }

    private func submenu(_ items: [NSMenuItem]) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.items = items
        return menu
    }
}
