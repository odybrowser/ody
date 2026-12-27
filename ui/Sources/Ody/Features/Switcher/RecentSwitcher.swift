import Foundation
import OdyIdentity

package struct RecentSwitcher: Equatable, Sendable {
    package enum Target: Hashable, Sendable { case next, previous }

    package static let maxShown = 5

    package private(set) var items: [ContentID]
    package private(set) var focused: ContentID
    package let requestedAt: Date

    package var shown: [ContentID] { Array(items.prefix(Self.maxShown)) }

    package init?(items: [ContentID], current: ContentID?, target: Target, at requestedAt: Date = .now) {
        guard let first = items.first else { return nil }
        self.items = Array(items.prefix(Self.maxShown + 1))
        self.requestedAt = requestedAt
        focused = first
        let shown = shown
        switch target {
        case .next: focused = shown[first == current ? min(1, shown.count - 1) : 0]
        case .previous: focused = shown[shown.count - 1]
        }
    }

    package mutating func focus(_ item: ContentID) {
        if shown.contains(item) { focused = item }
    }

    package mutating func focusAdjacent(_ offset: Int) {
        let shown = shown
        guard let index = shown.firstIndex(of: focused) else { return }
        focused = shown[(index + offset + shown.count) % shown.count]
    }

    package mutating func update(items: [ContentID]) {
        let index = shown.firstIndex(of: focused) ?? 0
        self.items = Array(items.prefix(Self.maxShown + 1))
        let shown = shown
        focused = shown[min(index, shown.count - 1)]
    }
}
