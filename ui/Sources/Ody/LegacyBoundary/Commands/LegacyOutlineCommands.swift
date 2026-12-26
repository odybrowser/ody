import AppKit
import OdyApplication
import OdyDomain

@MainActor
final class LegacyOutlineCommands: CommandHandling {
    weak var model: WindowModel?
    var revealCurrentTab: () -> Void = {}
    var toggleSidebar: () -> Void = {}

    func state(of command: OutlineCommand) -> CommandState {
        guard let model else { return .disabled }
        switch command {
        case .revealCurrentTab: return .enabled(model.selectedTabID != nil && model.peek == nil)
        case .togglePinnedSection:
            let collapsed = model.space.map { model.collapsedPinnedSpaces.contains($0.id) } ?? false
            return CommandState(
                isEnabled: model.space != nil, title: collapsed ? "Expand Pinned Tabs" : "Collapse Pinned Tabs")
        case .toggleSidebar:
            return CommandState(
                isEnabled: true, title: model.sidebarMode == .anchored ? "Hide Sidebar" : "Show Sidebar")
        case .newFolderIn(let space): return .enabled(model.state.isGlobal(space.rawValue))
        case .toggleGitHubFolder(let space):
            return CommandState(
                isEnabled: model.state.isGlobal(space.rawValue) && model.sidebarContext == .global,
                isOn: !model.state.gitHubFolders(in: space.rawValue).isEmpty)
        case .focusSidebar, .newFolder, .setAllFoldersExpanded: return .enabled
        }
    }

    func perform(_ command: OutlineCommand) {
        guard let model else { return }
        switch command {
        case .focusSidebar:
            model.revealSelectedRow()
            revealCurrentTab()
        case .revealCurrentTab: model.revealSelectedRow()
        case .toggleSidebar:
            if model.library == .spaces { model.exitLibrary() }
            toggleSidebar()
        case .togglePinnedSection: model.space.map { model.togglePinnedSection(of: $0.id) }
        case .newFolder: askFolderName(in: model)
        case .newFolderIn(let space):
            model.exitLibrary()
            model.createFolder(in: space.rawValue, startEditing: true)
        case .setAllFoldersExpanded(let expanded): model.setAllFoldersExpanded(expanded)
        case .toggleGitHubFolder(let space): model.toggleGitHubFolder(in: space.rawValue)
        }
    }

    private func askFolderName(in model: WindowModel) {
        guard let window = model.window, model.sidebarContext == .global else { return }
        let items = model.multiSelectedItemIDs
        DialogSheet.present(on: window) { [weak model] dismiss in
            TextInputDialog(
                title: "New Folder…", text: "", placeholder: "What are you organizing?", confirmTitle: "Create",
                isValidWhenEmpty: false
            ) { title in
                dismiss()
                guard let model else { return }
                if items.isEmpty {
                    model.createFolder(in: model.selectedSpaceID, title: title)
                } else {
                    model.createFolder(wrapping: items, title: title, startEditing: false)
                }
            } onCancel: {
                dismiss()
            }
        }
    }
}
