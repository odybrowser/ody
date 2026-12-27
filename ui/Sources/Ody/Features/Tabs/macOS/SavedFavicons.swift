import AppKit
import Observation
import OdyIdentity

@MainActor
@Observable
final class SavedFavicons {
    private var removed = 0
    @ObservationIgnored private let cache: FaviconCache

    init(directory: URL) {
        cache = FaviconCache(directory: directory)
    }

    func image(for content: ContentID) -> NSImage? {
        _ = removed
        return cache.image(for: content.rawValue)
    }

    func set(_ favicon: NSImage?, for content: ContentID) {
        if let favicon {
            cache.set(favicon, for: content.rawValue)
        } else if cache.remove(for: content.rawValue) {
            removed += 1
        }
    }

    func prune(keeping contents: Set<ContentID>) {
        cache.prune(keeping: Set(contents.map(\.rawValue)))
    }
}
