import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyProfiles

@MainActor
struct StoreTabMenu {
    let scope: WindowScope
    let content: ContentID
    let changeIcon: () -> Void
    var rename: () -> Void = {}

    private var records: WindowRecords { scope.records }
    private var liveLink: URL? { records.tab(holding: content)?.liveLink }

    func make() -> NSMenu {
        let selected = scope.picks.items
        if let item = records.item(of: content), selected.contains(item), selected.count > 1 || liveLink == nil {
            return StoreSelectionMenu(scope: scope, items: selected).make()
        }
        let favorite = records.isFavorite(content)
        let current = scope.selection.current == content
        let menu = NSMenu()
        menu.autoenablesItems = false
        let copy = MenuActionItem("Copy Link") { [scope, content] in scope.links.copy(content) }
        if current { copy.shortcut("c", [.shift, .command]) }
        menu.addItem(copy)
        if let url = scope.links.address(of: content) { menu.addItem(MenuActionItem("Share", submenu: .sharing(url))) }
        if let url = liveLink {
            if let title = scope.app.liveFolders.numberTitle(for: content) {
                menu.addItem(
                    MenuActionItem(title) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(url.lastPathComponent, forType: .string)
                    })
            }
            menu.addItem(.separator())
            menu.addItem(MenuActionItem("Archive Item") { [scope, content] in scope.closing.archivePinned(content) })
            return menu
        }
        menu.addItem(.separator())
        menu.addItem(MenuActionItem("Change Icon…", changeIcon))
        menu.addItem(
            MenuActionItem("Rename…") { [scope, content, rename] in
                guard favorite else { return rename() }
                scope.switching.select(content)
                askName()
            })
        let audio = scope.pageActions.audio(of: content)
        menu.addItem(
            MenuActionItem(
                audio?.isMuted == true ? "Unmute" : "Mute", enabled: audio.map { $0.isAudible || $0.isMuted } ?? false
            ) { [scope, content] in scope.pageActions.toggleMuted(content) })
        if scope.kind != .incognito, let scheme = scope.pages.contents[content]?.url?.scheme,
            scheme == "http" || scheme == "https"
        {
            menu.addItem(MenuActionItem("Customize Page…"))
        }
        if records.keepsAddress(content), let url = records.content(content)?.address {
            menu.addItem(editPinnedPage(url))
        }
        menu.addItem(.separator())
        if current {
            menu.addItem(
                MenuActionItem("Add Split View", enabled: scope.splits.canAddPane) { [scope] in
                    scope.splits.addPane()
                })
        } else {
            menu.addItem(
                MenuActionItem("Open in Split View", enabled: scope.splits.canOpen(content)) { [scope, content] in
                    scope.splits.open(content)
                })
        }
        menu.addItem(MenuActionItem("Duplicate") { [scope, content] in scope.pageActions.duplicate(content) })
        if scope.kind != .incognito { menu.addItem(move(favorite: favorite)) }
        menu.addItem(.separator())
        for item in removal(favorite: favorite, current: current) { menu.addItem(item) }
        return menu
    }

    private func editPinnedPage(_ url: URL) -> NSMenuItem {
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        submenu.addItem(
            MenuActionItem(
                "Replace Pinned URL with Current", enabled: scope.saving.liveLeftAddress(of: content) != nil
            ) { [scope, content] in scope.pageActions.keepCurrentAddress(of: content) })
        submenu.addItem(
            MenuActionItem("Edit…") { [scope, content] in
                guard let window = scope.window else { return }
                DialogSheet.present(on: window) { dismiss in
                    TextInputDialog(
                        title: "Edit Pinned URL",
                        message: "This is what opens first when you click this tab or its favicon.",
                        icon: scope.rowChrome.tileImage(of: content), text: url.absoluteString,
                        placeholder: "Enter a URL…", confirmTitle: "Save", width: 393
                    ) { text in
                        dismiss()
                        if let url = Self.typedURL(text) { scope.savedAddresses.setAddress(of: content, to: url) }
                    } onCancel: {
                        dismiss()
                    }
                }
            })
        return MenuActionItem("Edit Pinned Page", submenu: submenu)
    }

    private static func typedURL(_ text: String) -> URL? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(" ") else { return nil }
        let url = URL(string: text)
        return url?.scheme != nil && url?.host() != nil || url?.scheme == "about" ? url : URL(string: "https://" + text)
    }

    private func askName() {
        guard let window = scope.window else { return }
        DialogSheet.present(on: window) { [scope, content] dismiss in
            TextInputDialog(
                title: "Rename Tab…", text: scope.saving.title(of: content), placeholder: "Keep it short and sweet!",
                confirmTitle: "Rename"
            ) { title in
                scope.tabs.rename(content, to: title)
                dismiss()
            } onCancel: {
                dismiss()
            }
        }
    }

    private func move(favorite: Bool) -> NSMenuItem {
        guard favorite else {
            let item = records.item(of: content)
            return StoreSelectionMenu.move(item.map { [$0] } ?? [], from: records.space(of: content), in: scope)
        }
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        let profiles = NSMenu()
        profiles.autoenablesItems = false
        let own = records.profile(of: content)
        for profile in scope.app.profiles where scope.app.firstSpace(of: profile.id) != nil {
            let item = MenuActionItem(profile.name) { [scope, content] in
                scope.moves.moveFavorite(content, to: profile.id)
            }
            item.state = profile.id == own ? .on : .off
            profiles.addItem(item)
        }
        submenu.addItem(MenuActionItem("Profile", submenu: profiles))
        return MenuActionItem("Move to", submenu: submenu)
    }

    private func removal(favorite: Bool, current: Bool) -> [NSMenuItem] {
        let closing = scope.closing
        if favorite {
            let remove = MenuActionItem("Remove Favorite") { [content] in closing.removeFavorite(content) }
            guard current else { return [remove] }
            let close = MenuActionItem("Close Tab") { [content] in closing.close(content) }
            close.shortcut("w", .command)
            return [close, remove]
        }
        if records.isPinned(content) {
            return [MenuActionItem("Remove Pin") { [content] in closing.archivePinned(content) }]
        }
        let tabs = records.space(of: content).map(records.ordinary(in:)) ?? []
        return [
            MenuActionItem("Archive Tab") { [content] in closing.close(content) },
            StoreSelectionMenu.archiveOthers(keeping: [content], in: scope),
            MenuActionItem("Archive Tabs Below", enabled: tabs.last != content) { [content] in
                closing.archive(below: content)
            },
            .alternate(
                MenuActionItem("Archive Tabs Above", enabled: tabs.first != content) { [content] in
                    closing.archive(above: content)
                }),
        ]
    }
}
