import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
struct StoreSelectionMenu {
    let scope: WindowScope
    let items: [ItemID]

    func make() -> NSMenu {
        let records = scope.records
        let tabs = items.compactMap(\.tab)
        let contents = tabs.flatMap { records.tab($0)?.contents.ids.elements ?? [] }
        let hasFolders = tabs.count < items.count
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(
            MenuActionItem("Copy Links", enabled: !tabs.isEmpty) { [scope] in scope.links.copy(contents) })
        menu.addItem(.separator())
        menu.addItem(MenuActionItem("Change Icon…", enabled: false))
        let audio = contents.map(scope.pageActions.audio(of:))
        let muted = !contents.isEmpty && audio.allSatisfy { $0?.isMuted == true }
        menu.addItem(
            MenuActionItem(muted ? "Unmute" : "Mute", enabled: muted || audio.contains { $0?.isAudible == true }) {
                [scope] in scope.pageActions.toggleMuted(contents)
            })
        menu.addItem(.separator())
        menu.addItem(
            MenuActionItem("Open in Split View", enabled: !hasFolders && scope.splits.canOpen(contents)) { [scope] in
                scope.splits.open(contents)
            })
        menu.addItem(
            MenuActionItem("Duplicate", enabled: !hasFolders) { [scope] in
                for content in contents { scope.pageActions.duplicate(content) }
            })
        if scope.kind != .incognito {
            if !hasFolders {
                menu.addItem(Self.move(items, from: contents.first.flatMap(records.space(of:)), in: scope))
            }
            if scope.kind == .regular {
                menu.addItem(
                    MenuActionItem("New Folder with \(items.count) Items") { [scope, items] in
                        _ = scope.folders.wrap(items)
                    })
            }
        }
        menu.addItem(.separator())
        let pinned = contents.filter(records.isPinned)
        if !hasFolders, pinned.count == contents.count {
            menu.addItem(MenuActionItem("Remove Pins") { [scope] in scope.closing.archiveTogether(tabs) })
        } else if !hasFolders {
            menu.addItem(MenuActionItem("Archive Tabs") { [scope] in scope.closing.archiveTogether(tabs) })
            if pinned.isEmpty {
                menu.addItem(Self.archiveOthers(keeping: contents, in: scope))
                menu.addItem(MenuActionItem("Archive Tabs Below", enabled: false))
                menu.addItem(.alternate(MenuActionItem("Archive Tabs Above", enabled: false)))
            }
        } else {
            menu.addItem(MenuActionItem("Archive Items") { [scope, items] in Self.archive(items, in: scope) })
        }
        return menu
    }

    private static func archive(_ items: [ItemID], in scope: WindowScope) {
        guard let first = items.first, let store = scope.records.store(holding: first) else { return }
        let roots = store.records.topLevel(items)
        let loose = roots.compactMap(\.tab)
        if !loose.isEmpty { scope.closing.archiveTogether(loose) }
        scope.folders.confirmDeletion(of: roots.compactMap(\.folder))
    }

    static func move(_ items: [ItemID], from space: SpaceID?, in scope: WindowScope) -> NSMenuItem {
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        for entry in scope.features.spaces.spaces {
            let item = MenuActionItem(entry.name) { [scope] in scope.moves.move(items, to: entry.id) }
            item.state = entry.id == space ? .on : .off
            submenu.addItem(item)
        }
        submenu.addItem(.separator())
        submenu.addItem(
            MenuActionItem("New Space…") { [scope] in
                scope.features.spaces.beginCreation(after: scope.selection.shownSpace, moving: items)
            })
        return MenuActionItem("Move to", submenu: submenu)
    }

    static func archiveOthers(keeping contents: [ContentID], in scope: WindowScope) -> NSMenuItem {
        .alternate(
            MenuActionItem("Archive Other Tabs", enabled: scope.closing.hasOthers(than: contents)) { [scope] in
                scope.closing.archiveOthers(keeping: contents)
            })
    }
}
