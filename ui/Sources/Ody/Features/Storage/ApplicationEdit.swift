import Foundation
import OdyIdentity

package enum ApplicationEdit: Hashable, Sendable {
    case setDirectory([SpaceReference])
    case putWindow(SavedWindow)
    case forgetWindow(WindowID)
    case closeWindow(WindowID, at: Date)
    case reopenWindow(SavedWindow)
    case dropClosed(WindowID)
    case setLastSpace(SpaceID?)
    case setSessionGeneration(UInt64)
}

extension ApplicationRecords {
    mutating func apply(_ edit: ApplicationEdit) {
        switch edit {
        case .setDirectory(let references): directory = references
        case .putWindow(let window):
            guard !window.kind.isPrivate, closedWindow(window.id) == nil else { return }
            windows[window.id] = window
        case .forgetWindow(let id): windows[id] = nil
        case .closeWindow(let id, let date):
            guard let window = windows.removeValue(forKey: id), window.kind == .regular else { return }
            closed.append(ClosedWindow(window: window, closedAt: date))
        case .reopenWindow(let window):
            guard closedWindow(window.id) != nil else { return }
            closed.removeAll { $0.window.id == window.id }
            windows[window.id] = window
        case .dropClosed(let id): closed.removeAll { $0.window.id == id }
        case .setLastSpace(let space): lastSpace = space
        case .setSessionGeneration(let generation): sessionGeneration = generation
        }
    }
}
