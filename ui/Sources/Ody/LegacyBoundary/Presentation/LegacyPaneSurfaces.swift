import AppKit
import ODK
import OdyDomain

@MainActor
final class LegacyPaneSurfaces: PaneSurfaces {
    private weak var model: WindowModel?

    init(model: WindowModel) {
        self.model = model
    }

    func page(_ id: PageID, showing content: ContentID) -> (any Page)? {
        model?.pages[content.rawValue].flatMap { $0.id == id.rawValue ? $0 : nil }
    }

    func placeholder(for content: ContentID) -> NSImage? {
        model?.placeholder(for: content.rawValue)
    }
}
