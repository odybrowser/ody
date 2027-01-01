import AppKit
import OdyApplication
import OdyDomain
import OdyLiveFolders
import OdyProfiles

@MainActor
struct SpaceMenu {
    let commands: WindowCommands
    let spaces: SpaceEditorController
    let profiles: any ProfileQueries
    let space: SpaceEntry
    var inLibrary = false
    let changeIcon: () -> Void
    let rename: () -> Void
    let editTheme: () -> Void

    func make() -> NSMenu {
        let shared = space.isShared
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.items = [
            MenuActionItem("Change Space Icon…", shared ? changeIcon : nil),
            MenuActionItem("Rename Space…", shared ? rename : nil),
            MenuActionItem("Edit Theme Color…", shared ? editTheme : nil),
            MenuActionItem("Set Profile", submenu: profileMenu(), enabled: shared),
            .separator(),
            MenuActionItem("New Folder", .outline(.newFolderIn(space.id)), in: commands),
            MenuActionItem(
                "Live Folders", submenu: liveFolders(),
                enabled: commands.state(of: .outline(.toggleLiveFolder(.gitHubPullRequests, in: space.id))).isEnabled),
            .separator(),
            MenuActionItem("Share Space…"),
        ]
        if shared {
            let destinations = NSMenu()
            for other in spaces.spaces where other.id != space.id {
                destinations.addItem(
                    MenuActionItem(other.name, .spaces(.export(space.id, into: other.id)), in: commands))
            }
            if destinations.numberOfItems > 0 {
                menu.addItem(MenuActionItem("Export “\(space.name)” into Folder", submenu: destinations))
            }
        } else {
            menu.addItem(.separator())
            menu.addItem(MenuActionItem("Show Space Header"))
        }
        menu.addItem(.separator())
        if !inLibrary {
            menu.addItem(MenuActionItem("Manage Spaces…", .spaces(.manage), in: commands))
            menu.addItem(.separator())
        }
        menu.addItem(MenuActionItem("Delete Space", .spaces(.delete(space.id)), in: commands))
        return menu
    }

    private func liveFolders() -> NSMenu {
        let menu = NSMenu()
        for management in [FolderManagement.gitHubPullRequests, .gitHubIssues, .feed] {
            menu.addItem(
                MenuActionItem(
                    management.source.menuTitle, .outline(.toggleLiveFolder(management, in: space.id)), in: commands))
        }
        return menu
    }

    private func profileMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        for profile in profiles.profiles.sorted(by: { $0.name < $1.name }) {
            menu.addItem(MenuActionItem(profile.name, .spaces(.setProfile(profile.id, of: space.id)), in: commands))
        }
        menu.addItem(.separator())
        menu.addItem(MenuActionItem("New Profile…", .spaces(.newProfileFor(space.id)), in: commands))
        return menu
    }
}
