import AppKit

enum UndoAction {
    case undoCloseItems(groupID: UUID)
    case closeItems([UUID], undoPrompt: String)
    case closePeek(ownerID: UUID)
    case restoreFolder(ClosedFolder)
    case deleteFolder(UUID)
    case undoDeleteSpace(ClosedSpace)
    case deleteSpace(UUID)
    case undoTurnSpaceIntoFolder(SpaceTurnedIntoFolder)
    case turnSpaceIntoFolder(UUID, destinationID: UUID)
    case moveItems([(id: UUID, parentID: UUID, index: Int)], splits: [ClosedSplitView])
}

enum UndoStrings {
    static let archiveTab = "Archive Tab"
    static let archiveTabs = "Archive Tabs"
    static let closePeek = "Close Peek"
    static let deleteFolder = "Delete Folder"
    static let deleteSpace = "Delete Space"
    static let moveItem = "Move Item"
    static let moveItems = "Move Items"
    static let turnIntoFolder = "Turn into Folder"
    static let updateTheme = "Update Theme"
    static func clearTabs(_ count: Int) -> String { count == 1 ? "Clear Tab" : "Clear Tabs" }
}

@MainActor
final class ArcUndoManager {
    private final class UndoTarget {}

    private weak var undoManager: UndoManager?
    private var targets: [String: UndoTarget] = [:]
    private let perform: (UndoAction) -> Void

    init(_ undoManager: UndoManager?, perform: @escaping (UndoAction) -> Void) {
        self.undoManager = undoManager
        self.perform = perform
    }

    func registerUndos(_ actions: [UndoAction], _ name: String, _ invalidationID: String = UUID().uuidString) {
        guard let undoManager else { return }
        let target = UndoTarget()
        targets[invalidationID] = target
        undoManager.beginUndoGrouping()
        for (index, action) in actions.enumerated() {
            undoManager.registerUndo(withTarget: target) { [weak self] _ in
                self?.perform(action)
                if index == 0 { self?.targets[invalidationID] = nil }
            }
        }
        undoManager.endUndoGrouping()
        undoManager.setActionName(name)
    }

    func removeUndos(_ invalidationID: String) {
        guard let target = targets.removeValue(forKey: invalidationID) else { return }
        undoManager?.removeAllActions(withTarget: target)
    }
}
