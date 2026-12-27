import Foundation
import OdyApplication

extension WindowModel: WindowLayoutHost {
    var spaceIDs: [UUID] { spaces.map(\.id) }
    var isRegular: Bool { sidebarContext == .global }
    var librarySection: LibrarySection? { library }

    func viewLibrary() { viewLibrary(nil) }
    func holdsSpace(_ space: UUID) -> Bool { state.space(space) != nil }
    func holdsTab(_ tab: UUID) -> Bool { state.tree.tab(tab) != nil }
}
