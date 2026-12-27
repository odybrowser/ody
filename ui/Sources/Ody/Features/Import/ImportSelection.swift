import Foundation
import OdyDomain
import OdyProfiles

package struct ImportDestination: Identifiable, Equatable, Sendable {
    package let id: UUID
    package let name: String

    package init(id: UUID, name: String) {
        self.id = id
        self.name = name
    }
}

package struct ImportSelection<History: Sendable>: Sendable {
    package struct Profile: Identifiable, Sendable {
        package let id: UUID
        package let name: String
        package var favorites: [ImportedNode]
        package var history: History?
        package var destination: UUID?
        package var newName = ""

        package init(id: UUID = UUID(), name: String, favorites: [ImportedNode] = [], history: History? = nil) {
            self.id = id
            self.name = name
            self.favorites = favorites
            self.history = history
        }

        package var trimmedName: String { newName.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    package struct Space: Identifiable, Sendable {
        package let id: String
        package let profile: UUID
        package let name: String
        package var icon: String?
        package var theme: WindowTheme?
        package var pinned: [ImportedNode]
        package var unpinned: [ImportedNode]

        package init(
            id: String, profile: UUID, name: String, icon: String? = nil, theme: WindowTheme? = nil,
            pinned: [ImportedNode] = [], unpinned: [ImportedNode] = []
        ) {
            self.id = id
            self.profile = profile
            self.name = name
            self.icon = icon
            self.theme = theme
            self.pinned = pinned
            self.unpinned = unpinned
        }
    }

    package var profiles: [Profile] = []
    package var spaces: [Space] = []
    package var skipped = 0
    package var hasLiveFolders = false
    package var selected: Set<String> = []
    package var includeFavorites = true
    package var includeUnpinned = true
    package var includeHistory = true

    package init() {}

    package var selectedSpaces: [Space] { spaces.filter { selected.contains($0.id) } }

    package var selectedProfiles: [Profile] {
        let ids = Set(selectedSpaces.map(\.profile))
        return profiles.filter { ids.contains($0.id) }
    }

    package var tabCount: Int {
        var total = 0
        for space in selectedSpaces {
            for item in space.pinned { total += item.tabCount }
            if includeUnpinned { for item in space.unpinned { total += item.tabCount } }
        }
        if includeFavorites {
            for profile in selectedProfiles { for item in profile.favorites { total += item.tabCount } }
        }
        return total
    }

    package mutating func prepare(existing: [ImportDestination], imported: Set<String>) {
        selected = Set(spaces.map(\.id)).subtracting(imported)
        var names = Set(existing.map(\.name)).union(ProfileNames.reserved)
        for index in profiles.indices {
            let base = String(profiles[index].name.prefix(480))
            var name = base
            var suffix = 2
            while !names.insert(name).inserted {
                name = "\(base) (\(suffix))"
                suffix += 1
            }
            profiles[index].newName = name
        }
    }

    package func problem(existing: [ImportDestination]) -> String? {
        var names = Set(existing.map(\.name))
        var destinations = Set<UUID>()
        for profile in selectedProfiles {
            if let destination = profile.destination {
                guard existing.contains(where: { $0.id == destination }) else { return "Choose an available Profile." }
                guard destinations.insert(destination).inserted else {
                    return "Choose a separate destination for each Profile."
                }
            } else {
                guard ProfileNames.isValid(profile.trimmedName) else {
                    return "Enter a valid name for each new Profile."
                }
                guard names.insert(profile.trimmedName).inserted else { return "Give each new Profile a unique name." }
            }
        }
        return nil
    }
}
