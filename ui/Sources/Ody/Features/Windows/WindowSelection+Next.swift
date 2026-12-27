import Foundation
import OdyDomain
import OdyIdentity

extension WindowSelection {
    package struct Liveness {
        package var activeAt: (ContentID) -> Date?
        package var isLive: (ContentID) -> Bool

        package init(activeAt: @escaping (ContentID) -> Date?, isLive: @escaping (ContentID) -> Bool) {
            self.activeAt = activeAt
            self.isLive = isLive
        }
    }

    package func next(
        closing content: ContentID, deselecting: Bool, in space: SpaceID, alsoClosing others: Set<ContentID> = [],
        liveness: Liveness
    ) -> ContentID? {
        let panes = records.presented(with: content).filter { $0 == content || !others.contains($0) }
        if panes.count > 1, let index = panes.firstIndex(of: content) {
            return panes[index + 1 < panes.count ? index + 1 : index - 1]
        }
        let excluded = others.union(deselected)
        if !deselecting, let opened = openerChoice(closing: content, in: space, excluding: excluded) { return opened }
        if let previous, previous != content, !excluded.contains(previous), records.isSelectable(previous, in: space) {
            return previous
        }
        guard !deselecting else { return nil }
        let staying = { (candidate: ContentID) in candidate != content && !excluded.contains(candidate) }
        let today = records.ordinary(in: space)
        if let index = today.firstIndex(of: content),
            let neighbour = today[..<index].last(where: staying) ?? today[(index + 1)...].first(where: staying)
        {
            return neighbour
        }
        let active = records.contents(in: space).compactMap { candidate in
            liveness.activeAt(candidate).flatMap {
                staying(candidate) && liveness.isLive(candidate) ? (candidate, $0) : nil
            }
        }
        return active.max { $0.1 < $1.1 }?.0
    }

    private func openerChoice(closing content: ContentID, in space: SpaceID, excluding excluded: Set<ContentID>)
        -> ContentID?
    {
        guard let record = records.content(content) else { return nil }
        let today = records.ordinary(in: space).filter { $0 == content || !excluded.contains($0) }
        let index = today.firstIndex(of: content)
        let opener = { (candidate: ContentID) in self.records.content(candidate)?.opener }
        if let index {
            let neighbours = [index - 1, index + 1].filter(today.indices.contains).map { today[$0] }
            if let child = neighbours.first(where: { opener($0) == content }) { return child }
        }
        if openerPool.contains(content), let index, let source = record.opener,
            let sibling = today[(index + 1)...].first(where: { opener($0) == source && openerPool.contains($0) })
        {
            return sibling
        }
        guard let before = record.shownBeforeCreation, !excluded.contains(before), openerPool.contains(before),
            records.isSelectable(before, in: space),
            records.isFavorite(before) || records.space(of: before) == shownSpace
        else { return nil }
        return before
    }
}
