import AppKit
import OdyApplication
import OdyDomain

@MainActor
final class StoreOutlineCommands: CommandHandling {
    weak var scope: WindowScope?

    func state(of command: OutlineCommand) -> CommandState {
        guard let scope else { return .disabled }
        let shown = scope.selection.shownSpace
        switch command {
        case .revealCurrentTab: return .enabled(scope.selection.current != nil && scope.peeks.front == nil)
        case .togglePinnedSection:
            let collapsed = scope.state.local.collapsedPinned.contains(shown)
            return CommandState(isEnabled: true, title: collapsed ? "Expand Pinned Tabs" : "Collapse Pinned Tabs")
        case .toggleSidebar:
            return CommandState(
                isEnabled: true, title: scope.chrome.mode == .anchored ? "Hide Sidebar" : "Show Sidebar")
        case .newFolderIn(let space): return .enabled(scope.app.isShared(space))
        case .toggleLiveFolder(let management, let space):
            return CommandState(
                isEnabled: scope.app.isShared(space) && scope.kind == .regular,
                isOn: management == .feed ? nil : scope.folders.live(management, in: space) != nil)
        case .focusSidebar, .newFolder, .setAllFoldersExpanded: return .enabled
        }
    }

    func perform(_ command: OutlineCommand) {
        guard let scope else { return }
        switch command {
        case .focusSidebar:
            scope.revealSelectedRow()
            scope.features.layout.revealCurrentTab()
        case .revealCurrentTab: scope.revealSelectedRow()
        case .toggleSidebar:
            if scope.library.section == .spaces { scope.library.exit() }
            scope.features.layout.toggleSidebar()
        case .togglePinnedSection: scope.state.togglePinned(of: scope.selection.shownSpace)
        case .newFolder: askFolderName(in: scope)
        case .newFolderIn(let space):
            scope.library.exit()
            _ = scope.folders.create(in: space, startEditing: true)
        case .setAllFoldersExpanded(let expanded):
            scope.state.setAllExpanded(expanded, in: scope.selection.shownSpace)
        case .toggleLiveFolder(let management, let space): scope.folders.toggleLive(management, in: space)
        }
    }

    private func askFolderName(in scope: WindowScope) {
        guard let window = scope.window, scope.kind == .regular else { return }
        let items = scope.picks.items
        DialogSheet.present(on: window) { [weak scope] dismiss in
            TextInputDialog(
                title: "New Folder…", text: "", placeholder: "What are you organizing?", confirmTitle: "Create",
                isValidWhenEmpty: false
            ) { title in
                dismiss()
                guard let scope else { return }
                if items.isEmpty {
                    _ = scope.folders.create(in: scope.selection.shownSpace, title: title)
                } else {
                    _ = scope.folders.wrap(items, title: title, startEditing: false)
                }
            } onCancel: {
                dismiss()
            }
        }
    }
}

@MainActor
final class StoreLibraryCommands: CommandHandling {
    weak var scope: WindowScope?

    func state(of command: LibraryCommand) -> CommandState {
        guard let scope else { return .disabled }
        let section = scope.library.section
        switch command {
        case .toggle: return CommandState(isEnabled: true, title: section != nil ? "Close Library" : "Open Library…")
        case .toggleDownloads:
            return CommandState(
                isEnabled: true, title: section == .downloads ? "Hide Downloads" : "View Downloads…")
        case .toggleArchive:
            return CommandState(
                isEnabled: true, title: showsClosedTabs(in: scope) ? "Hide Archive" : "View Archive…")
        case .viewMedia: return .enabled
        case .clearArchive: return .enabled(!scope.archive.entries.isEmpty)
        }
    }

    func perform(_ command: LibraryCommand) {
        guard let scope else { return }
        let library = scope.library
        switch command {
        case .toggle: if library.section != nil { library.exit() } else { library.view() }
        case .toggleDownloads: if library.section == .downloads { library.exit() } else { library.view(.downloads) }
        case .toggleArchive:
            guard !showsClosedTabs(in: scope) else { return library.exit() }
            scope.hosts.library?.show(.closedTabs)
            library.view(.archive)
        case .viewMedia: library.view(.media)
        case .clearArchive: confirmClearing(in: scope)
        }
    }

    private func showsClosedTabs(in scope: WindowScope) -> Bool {
        scope.library.section == .archive && scope.app.home.historySource == .closedTabs
    }

    private func confirmClearing(in scope: WindowScope) {
        let alert = NSAlert()
        alert.messageText = "Clear the Archive?"
        alert.informativeText = "Every archived tab is removed. This can't be undone."
        alert.addButton(withTitle: "Clear")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        for store in scope.records.visible { _ = try? store.commit(.clearArchive) }
    }
}
