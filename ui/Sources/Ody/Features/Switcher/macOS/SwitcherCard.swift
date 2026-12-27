import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

struct SwitcherCard {
    struct Pane: Identifiable {
        let id: ContentID
        let picture: NSImage?
        let icon: AnyView
    }

    struct Peek {
        let picture: NSImage?
        let icon: NSImage?
    }

    let title: String
    let panes: [Pane]
    let isVertical: Bool
    let peek: Peek?
}

@MainActor
protocol SwitcherCards: AnyObject {
    var theme: WindowTheme { get }
    var nextShortcut: ARCKeyboardShortcut? { get }
    var previousShortcut: ARCKeyboardShortcut? { get }

    func card(for content: ContentID) -> SwitcherCard?
}

enum SwitcherShortcut {
    static let next = "cycleNextTab"
    static let previous = "cyclePreviousTab"
}
