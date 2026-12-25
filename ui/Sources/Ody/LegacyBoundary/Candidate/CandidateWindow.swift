import Foundation
import OdyApplication
import OdyDomain

@MainActor
struct CandidateWindow {
    let closed: ClosedTabs
    let archive: WindowArchive
    weak var model: WindowModel?
    weak var undo: UndoManager?
}

extension WindowStyle {
    var surface: Space.Surface? {
        switch self {
        case .standard(.global): nil
        case .standard(.standalone): .standalone
        case .standard(.incognito): .incognito
        case .little: .little
        }
    }
}
