#if DEBUG
    import Foundation
    import OdyDomain

    enum RehearsalStep: Decodable {
        case commit(context: ContextID, edits: [TabEdit], as: String?)
        case revert(context: ContextID, of: String?)
        case close(
            window: WindowID, context: ContextID, tabs: [TabID], name: String, focused: ContentID?,
            handles: [ContentID: ClosedPageSessionID]?)
        case closeContent(
            window: WindowID, context: ContextID, content: ContentID, name: String, handle: ClosedPageSessionID?)
        case closeThroughRuntime(
            window: WindowID, context: ContextID, tabs: [TabID], name: String, focused: ContentID?)
        case reopenLast(window: WindowID)
        case undo(window: WindowID)
        case redo(window: WindowID)
        case restoreArchived(window: WindowID, entry: ArchiveEntryID)
        case deleteArchived(window: WindowID, entry: ArchiveEntryID)
        case addSpace(context: ContextID, space: Space, at: Int?)
        case removeSpace(space: SpaceID)
        case moveSpace(space: SpaceID, to: Int)
        case openWindow(surface: Space.Surface?)
        case closeWindow(window: WindowID)
        case snapshot(label: String)
    }
#endif
