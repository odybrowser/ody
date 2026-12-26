import AppKit
import OdyApplication

@MainActor
final class LegacyLibraryCommands: CommandHandling {
    weak var model: WindowModel?

    func state(of command: LibraryCommand) -> CommandState {
        guard let model else { return .disabled }
        switch command {
        case .toggle:
            return CommandState(isEnabled: true, title: model.library != nil ? "Close Library" : "Open Library…")
        case .toggleDownloads:
            return CommandState(isEnabled: true, title: model.showingDownloads ? "Hide Downloads" : "View Downloads…")
        case .toggleArchive:
            return CommandState(isEnabled: true, title: model.showingArchive ? "Hide Archive" : "View Archive…")
        case .viewMedia: return .enabled
        case .clearArchive: return .enabled(!model.state.archive.isEmpty)
        }
    }

    func perform(_ command: LibraryCommand) {
        guard let model else { return }
        switch command {
        case .toggle: if model.library != nil { model.exitLibrary() } else { model.viewLibrary() }
        case .toggleDownloads: if model.showingDownloads { model.exitLibrary() } else { model.viewLibrary(.downloads) }
        case .toggleArchive: if model.showingArchive { model.exitLibrary() } else { model.viewLibrary(.archive) }
        case .viewMedia: model.viewLibrary(.media)
        case .clearArchive: confirmClearing(in: model)
        }
    }

    private func confirmClearing(in model: WindowModel) {
        let alert = NSAlert()
        alert.messageText = "Clear the Archive?"
        alert.informativeText = "Every archived tab is removed. This can't be undone."
        alert.addButton(withTitle: "Clear")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn { model.clearArchive() }
    }
}
