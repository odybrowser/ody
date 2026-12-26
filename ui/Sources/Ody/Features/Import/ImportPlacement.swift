import Foundation
import OdyDomain

package struct ImportPlacement: Sendable {
    package struct Profile: Sendable {
        package let destination: UUID
        package var favorites: [ImportedNode]

        package init(destination: UUID, favorites: [ImportedNode] = []) {
            self.destination = destination
            self.favorites = favorites
        }
    }

    package struct Space: Sendable {
        package let source: String?
        package let profile: UUID
        package let name: String?
        package var icon: String?
        package var theme: WindowTheme?
        package var pinned: [ImportedNode]
        package var unpinned: [ImportedNode]

        package init(
            source: String? = nil, profile: UUID, name: String? = nil, icon: String? = nil,
            theme: WindowTheme? = nil, pinned: [ImportedNode] = [], unpinned: [ImportedNode] = []
        ) {
            self.source = source
            self.profile = profile
            self.name = name
            self.icon = icon
            self.theme = theme
            self.pinned = pinned
            self.unpinned = unpinned
        }
    }

    package var profiles: [Profile]
    package var spaces: [Space]

    package init(profiles: [Profile] = [], spaces: [Space] = []) {
        self.profiles = profiles
        self.spaces = spaces
    }
}

extension ImportSelection {
    package func placement(destinations: [UUID: UUID]) -> ImportPlacement? {
        var placement = ImportPlacement()
        for profile in selectedProfiles {
            guard let destination = destinations[profile.id] else { return nil }
            placement.profiles.append(
                .init(destination: destination, favorites: includeFavorites ? profile.favorites : []))
        }
        for space in selectedSpaces {
            guard let destination = destinations[space.profile] else { return nil }
            placement.spaces.append(
                .init(
                    source: space.id, profile: destination, name: space.name, icon: space.icon, theme: space.theme,
                    pinned: space.pinned, unpinned: includeUnpinned ? space.unpinned : []))
        }
        return placement.spaces.isEmpty ? nil : placement
    }
}
