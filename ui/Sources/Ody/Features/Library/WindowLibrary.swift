import Foundation
import Observation

@MainActor
@Observable
package final class WindowLibrary {
    package private(set) var section: LibrarySection?
    @ObservationIgnored package var changed: (LibrarySection?) -> Void = { _ in }
    @ObservationIgnored package let home: StorableHome
    @ObservationIgnored private let kind: WindowKind

    package init(home: StorableHome, kind: WindowKind) {
        self.home = home
        self.kind = kind
    }

    package var sections: [LibrarySection] { kind.isPrivate ? [.media, .downloads] : LibrarySection.allCases }

    package var last: LibrarySection {
        sections.contains(home.lastSelectedHomePage) ? home.lastSelectedHomePage : sections[0]
    }

    package var showsArchive: Bool { section == .archive }

    package func view(_ wanted: LibrarySection? = nil) {
        set(wanted.flatMap { sections.contains($0) ? $0 : nil } ?? last)
    }

    package func exit() {
        set(nil)
    }

    private func set(_ wanted: LibrarySection?) {
        guard wanted != section else { return }
        section = wanted
        if let wanted { home.lastSelectedHomePage = wanted }
        changed(wanted)
    }
}
