import AppKit
import OdyApplication
import OdyDomain

@MainActor
struct FolderRowMenu {
    let sidebar: WindowSidebar
    let chrome: any SidebarRowChrome
    let row: FolderRowState
    let changeIcon: () -> Void
    let rename: () -> Void

    func make() -> NSMenu {
        let folder = row.folder
        let selected = sidebar.selection
        if selected.contains(.folder(folder)), selected.count > 1 || !row.isManaged { return make(several: selected) }
        let menu = NSMenu()
        menu.autoenablesItems = false
        if row.isManaged {
            let options = chrome.managedFolderOptions(for: folder)
            menu.items = [
                MenuActionItem(options?.title ?? "Live Folder", submenu: options),
                .separator(),
                MenuActionItem("Change Icon…", changeIcon),
                MenuActionItem("Rename…", rename),
                .separator(),
                MenuActionItem("Delete Live Folder") { [sidebar] in sidebar.perform(.deleteFolders([folder])) },
            ]
            return menu
        }
        let copyLinks = MenuActionItem("Copy All Links") { [sidebar] in
            sidebar.perform(.copyLinks(folder, asMarkdown: false))
        }
        let copyMarkdown = MenuActionItem("Copy All Links as Markdown") { [sidebar] in
            sidebar.perform(.copyLinks(folder, asMarkdown: true))
        }
        copyLinks.isHidden = !row.holdsItems
        copyMarkdown.isHidden = copyLinks.isHidden
        menu.items = [
            MenuActionItem("Share Folder…"),
            .separator(),
            MenuActionItem("New Nested Folder…", enabled: row.canNest) { [sidebar] in
                sidebar.perform(.newNestedFolder(folder))
            },
            MenuActionItem("Turn “\(row.displayTitle)” into Space") { [sidebar] in
                sidebar.perform(.turnFolderIntoSpace(folder))
            },
            copyLinks,
            .alternate(copyMarkdown),
            .separator(),
            MenuActionItem("Change Icon…", changeIcon),
            MenuActionItem("Rename…", rename),
            .separator(),
            MenuActionItem("Duplicate") { [sidebar] in sidebar.perform(.duplicateFolder(folder)) },
            move,
            .separator(),
            MenuActionItem("Delete") { [sidebar] in sidebar.perform(.deleteFolders([folder])) },
        ]
        return menu
    }

    private var move: NSMenuItem {
        let items = [ItemID.folder(row.folder)]
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        for destination in row.destinations {
            let item = MenuActionItem(destination.name, enabled: destination.isAllowed) { [sidebar] in
                sidebar.perform(.moveItems(items, to: destination.space))
            }
            item.state = destination.space == row.home ? .on : .off
            submenu.addItem(item)
        }
        submenu.addItem(.separator())
        submenu.addItem(MenuActionItem("New Space…") { [sidebar] in sidebar.perform(.moveItemsToNewSpace(items)) })
        return MenuActionItem("Move to", submenu: submenu)
    }

    private func make(several items: [ItemID]) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        if row.allowsGrouping {
            menu.addItem(
                MenuActionItem("New Folder with \(items.count) Items") { [sidebar] in
                    sidebar.perform(.wrapInFolder(items))
                })
            menu.addItem(.separator())
        }
        menu.addItem(
            MenuActionItem("Delete Folders", enabled: items.allSatisfy { $0.folder != nil }) { [sidebar] in
                sidebar.perform(.deleteFolders(items.compactMap(\.folder)))
            })
        return menu
    }
}
