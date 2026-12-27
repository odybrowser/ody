import Foundation
import Observation
import OdyApplication

@MainActor
@Observable
final class WindowLibrary {
    private(set) var section: LibrarySection?
    @ObservationIgnored var changed: (LibrarySection?) -> Void = { _ in }
    @ObservationIgnored let home: StorableHome
    @ObservationIgnored private let kind: WindowKind

    init(home: StorableHome, kind: WindowKind) {
        self.home = home
        self.kind = kind
    }

    var sections: [LibrarySection] { kind.isPrivate ? [.media, .downloads] : LibrarySection.allCases }

    var last: LibrarySection {
        sections.contains(home.lastSelectedHomePage) ? home.lastSelectedHomePage : sections[0]
    }

    var showsArchive: Bool { section == .archive }

    func view(_ wanted: LibrarySection? = nil) {
        set(wanted.flatMap { sections.contains($0) ? $0 : nil } ?? last)
    }

    func exit() {
        set(nil)
    }

    private func set(_ wanted: LibrarySection?) {
        guard wanted != section else { return }
        section = wanted
        if let wanted { home.lastSelectedHomePage = wanted }
        changed(wanted)
    }
}
