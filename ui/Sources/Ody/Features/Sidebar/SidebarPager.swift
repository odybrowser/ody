import OdyIdentity

package struct SidebarPager: Equatable, Sendable {
    package struct Page: Equatable, Sendable {
        package let space: SpaceID
        package let profile: ProfileID
        package let favorites: FavoritesList.Membership
        package let holdsExtensions: Bool

        package init(space: SpaceID, profile: ProfileID, favorites: FavoritesList.Membership, holdsExtensions: Bool) {
            self.space = space
            self.profile = profile
            self.favorites = favorites
            self.holdsExtensions = holdsExtensions
        }
    }

    package struct Run<Key: Hashable & Sendable>: Equatable, Sendable, Identifiable {
        package let key: Key
        package let spaces: [SpaceID]
        package let pages: ClosedRange<Int>

        package var id: SpaceID { spaces[0] }

        package func shift(at position: Double) -> Double {
            min(max(position, Double(pages.lowerBound)), Double(pages.upperBound)) - position
        }

        package func space(showing shown: SpaceID?) -> SpaceID {
            shown.flatMap { spaces.contains($0) ? $0 : nil } ?? spaces[0]
        }
    }

    package let pages: [Page?]

    package init(pages: [Page?]) {
        self.pages = pages
    }

    package var favoriteRuns: [Run<FavoritesList.Membership>] { runs(\.favorites) }

    package var extensionRuns: [Run<ProfileID>] { runs { $0.holdsExtensions ? $0.profile : nil } }

    package func index(nearest position: Double) -> Int? {
        pages.isEmpty ? nil : min(max(Int(position.rounded()), 0), pages.count - 1)
    }

    private func runs<Key: Hashable & Sendable>(_ key: (Page) -> Key?) -> [Run<Key>] {
        var found: [Run<Key>] = []
        var open: (key: Key, spaces: [SpaceID], first: Int)?
        func close(before index: Int) {
            guard let run = open else { return }
            found.append(Run(key: run.key, spaces: run.spaces, pages: run.first...(index - 1)))
            open = nil
        }
        for (index, page) in pages.enumerated() {
            let next = page.flatMap(key)
            if let next, let page, open?.key == next {
                open?.spaces.append(page.space)
                continue
            }
            close(before: index)
            if let next, let page { open = (next, [page.space], index) }
        }
        close(before: pages.count)
        return found
    }
}
