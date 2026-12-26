import OdyDomain

package enum FocusBlocker: String, Hashable, Sendable, Codable {
    case commandBar
    case dialog
    case extensionRequest
    case sidebarPreview
}

package enum FocusReason: String, Sendable, Codable {
    case selection
    case hostAttached
    case overlayDismissed
    case commandBarDismissed
    case peekPresented
    case peekReturn
    case windowBecameKey
    case previewClosed
    case fullscreenEntered
    case fullscreenReturn
    case navigation

    package var yieldsTo: Set<FocusBlocker> {
        switch self {
        case .selection: [.commandBar, .dialog, .extensionRequest, .sidebarPreview]
        case .hostAttached, .overlayDismissed, .peekReturn, .windowBecameKey, .previewClosed, .fullscreenReturn:
            [.commandBar, .dialog, .extensionRequest]
        case .commandBarDismissed: [.dialog]
        case .peekPresented, .fullscreenEntered, .navigation: []
        }
    }

    package var namesItsPage: Bool {
        switch self {
        case .peekPresented, .peekReturn, .fullscreenEntered, .fullscreenReturn, .navigation: true
        case .selection, .hostAttached, .overlayDismissed, .commandBarDismissed, .windowBecameKey, .previewClosed:
            false
        }
    }

    package var waitsATurn: Bool { self == .selection }
}

package struct FocusSurface: Equatable, Sendable {
    package var isOpen: Bool
    package var blockers: Set<FocusBlocker>
    package var target: PageID?
    package var generation: UInt64

    package init(isOpen: Bool, blockers: Set<FocusBlocker>, target: PageID?, generation: UInt64) {
        self.isOpen = isOpen
        self.blockers = blockers
        self.target = target
        self.generation = generation
    }
}

package struct FocusIntent: Equatable, Sendable, Codable {
    package let ticket: UInt64
    package let reason: FocusReason
    package let page: PageID?
    package let generation: UInt64
}

package enum FocusOutcome: Equatable, Sendable, Codable {
    case applied(PageID)
    case awaitsHost(PageID)
    case waiting
    case blocked(FocusBlocker)
    case notTheTarget
    case noTarget
    case replaced
    case cancelled
    case windowClosed
}

package struct FocusDecision: Equatable, Sendable, Codable {
    package let intent: FocusIntent
    package let outcome: FocusOutcome
}
