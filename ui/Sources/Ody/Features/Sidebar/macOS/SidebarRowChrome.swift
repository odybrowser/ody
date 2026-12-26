import AppKit
import OdyDomain
import SwiftUI

@MainActor
protocol SidebarRowChrome: AnyObject {
    var archiveShortcut: ARCKeyboardShortcut? { get }
    func favicon(of content: ContentID) -> AnyView
    func tileImage(of content: ContentID) -> NSImage?
    func siteImage(of content: ContentID) -> NSImage?
    func peekFavicon(of content: ContentID) -> NSImage?
    func unreadBadge(of content: ContentID, shown: Bool) -> AnyView
    func splitBadge(count: Int) -> AnyView
    func tabMenu(for content: ContentID, changeIcon: @escaping () -> Void, rename: @escaping () -> Void) -> NSMenu
    func folderMenu(for folder: FolderID, changeIcon: @escaping () -> Void, rename: @escaping () -> Void) -> NSMenu
    func previews(_ content: ContentID, eligible: Bool) -> Bool
    func combinedCount(_ members: [UUID], onto content: ContentID) -> Int
    func grab(_ grab: SidebarRowGrab, with drag: SidebarDrag?, layout: WindowLayoutController)
    func drop(with drag: SidebarDrag?, layout: WindowLayoutController)
}

struct SidebarRowGrab {
    let item: ItemID
    var isPinned = false
    var isFavorite = false
    var glyph = SidebarCellButton.Glyph.close
    let location: CGPoint
    let start: CGPoint
    var previous: ContentID?
    var members: [ItemID] = []
}

enum SidebarRowPlace {
    case sidebar
    case card
}

enum SidebarRowPress {
    @MainActor
    static var picks: Bool {
        let event = NSApp.currentEvent
        let flags = event?.type == .leftMouseDown ? event?.modifierFlags ?? [] : NSEvent.modifierFlags
        return !flags.contains(.option) && (flags.contains(.command) || flags.contains(.shift))
    }

    @MainActor
    static var toggles: Bool {
        let event = NSApp.currentEvent
        let flags = event?.type == .leftMouseDown ? event?.modifierFlags ?? [] : NSEvent.modifierFlags
        return flags.contains(.command)
    }
}
