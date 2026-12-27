import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class StoreSplitPaneActions: SplitPaneActions {
    weak var scope: WindowScope?

    var canAdd: Bool { scope?.splits.canAddPane ?? false }

    func add(at index: Int?, orientation: TabLayout.Orientation) {
        scope?.splits.addPane(at: index, orientation: orientation)
    }

    func orientation(of split: TabID) -> TabLayout.Orientation? { scope?.records.tab(split)?.layout?.orientation }

    func panes(beside content: ContentID) -> [ContentID] { scope?.records.presented(with: content) ?? [] }

    func move(_ content: ContentID, by offset: Int) { scope?.splits.movePane(content, by: offset) }

    func separate(_ content: ContentID) { scope?.splits.separate(content) }

    func flip(_ split: TabID) { scope?.splits.flip(split) }

    func close(_ content: ContentID) { scope?.closing.archivePinned(content) }
}

@MainActor
final class StorePaneSurfaces: PaneSurfaces {
    private let pages: WindowPages

    init(pages: WindowPages) {
        self.pages = pages
    }

    func page(_ id: PageID, showing content: ContentID) -> (any Page)? {
        pages.contents[content].flatMap { $0.id == id.rawValue ? $0 : nil }
    }

    func placeholder(for content: ContentID) -> NSImage? { pages.placeholder(for: content) }
}
