import Foundation
import Observation
import OdyIdentity

@MainActor
@Observable
package final class WindowSelection {
    package enum Change: Equatable, Sendable {
        case space(previous: SpaceID)
        case content
    }

    package private(set) var shownSpace: SpaceID
    package private(set) var chosen: [SpaceID: ContentID] = [:]
    @ObservationIgnored package var isSuspended: () -> Bool = { false }
    @ObservationIgnored package var changed: (Change) -> Void = { _ in }
    @ObservationIgnored package private(set) var count = 0
    @ObservationIgnored package var deselected: Set<ContentID> = []
    @ObservationIgnored package var reopenable: ContentID?
    @ObservationIgnored package var openerPool: Set<ContentID> = []
    @ObservationIgnored package var referrers: [ContentID: ContentID] = [:]
    @ObservationIgnored package private(set) var previous: ContentID?
    @ObservationIgnored private var expiry: Task<Void, Never>?
    @ObservationIgnored let records: WindowRecords

    package init(records: WindowRecords, shownSpace: SpaceID) {
        self.records = records
        self.shownSpace = shownSpace
    }

    package var current: ContentID? { isSuspended() ? nil : chosen[shownSpace] }

    package var presented: [ContentID] { current.map(records.presented(with:)) ?? [] }

    package var membership: WindowMembership { WindowMembership(shownSpace: shownSpace, selection: chosen) }

    package func choose(_ content: ContentID?, in space: SpaceID) {
        guard chosen[space] != content else { return }
        chosen[space] = content
        count += 1
        changed(.content)
    }

    package func show(_ space: SpaceID) {
        guard space != shownSpace else { return }
        let previous = shownSpace
        shownSpace = space
        changed(.space(previous: previous))
    }

    package func restore(_ membership: WindowMembership) {
        chosen = membership.selection
        if let space = membership.shownSpace { shownSpace = space }
        count += 1
    }

    package func note(_ content: ContentID, after current: ContentID?) {
        let presented = records.presented(with: content)
        deselected.subtract(presented)
        reopenable = nil
        if !openerPool.contains(content) {
            openerPool = []
        } else if records.keepsAddress(content) {
            openerPool = [content]
        }
        if current.map({ !presented.contains($0) }) ?? true { remember(current) }
    }

    package func noteCreation(_ content: ContentID, opener: ContentID?, peekOwner: ContentID?) -> ContentID? {
        let before = peekOwner ?? opener ?? current
        if let peekOwner {
            openerPool = [peekOwner, content]
        } else if let opener {
            openerPool.formUnion([opener, content])
        } else {
            openerPool = Set([before, content].compactMap { $0 })
        }
        return before
    }

    package func forget(where exists: (ContentID) -> Bool) {
        for (space, content) in chosen where !records.isSelectable(content, in: space) { choose(nil, in: space) }
        if let content = reopenable, !exists(content) { reopenable = nil }
        if let content = previous, !exists(content) { remember(nil) }
        deselected = deselected.filter(exists)
        referrers = referrers.filter { exists($0.key) }
    }

    private func remember(_ content: ContentID?) {
        guard previous != content else { return }
        previous = content
        expiry?.cancel()
        guard content != nil else { return }
        expiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(300))
            if !Task.isCancelled { self?.remember(nil) }
        }
    }
}
