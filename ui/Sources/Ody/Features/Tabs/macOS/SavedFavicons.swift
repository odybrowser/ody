import AppKit
import Observation
import OdyIdentity

@MainActor
@Observable
final class SavedFavicons {
    private var changes = 0
    @ObservationIgnored private let cache: FaviconCache

    init(directory: URL) {
        cache = FaviconCache(directory: directory)
    }

    func image(for content: ContentID) -> NSImage? {
        _ = changes
        return cache.image(for: content.rawValue)
    }

    func set(_ favicon: NSImage?, for content: ContentID) {
        if let favicon {
            let isFirst = cache.image(for: content.rawValue) == nil
            cache.set(favicon, for: content.rawValue)
            if isFirst, cache.image(for: content.rawValue) != nil { changes += 1 }
        } else if cache.remove(for: content.rawValue) {
            changes += 1
        }
    }

    func prune(keeping contents: Set<ContentID>) {
        cache.prune(keeping: Set(contents.map(\.rawValue)))
    }
}
