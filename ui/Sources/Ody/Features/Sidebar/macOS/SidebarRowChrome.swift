import AppKit
import OdyIdentity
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
    func managedFolderOptions(for folder: FolderID) -> NSMenu?
    func previews(_ content: ContentID, eligible: Bool) -> Bool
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
