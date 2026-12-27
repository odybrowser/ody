import Foundation
import OdyApplication

struct LegacyWindowRecord: Codable {
    let id: UUID
    var selectedSpaceID: UUID
    var sidebarMode: SidebarMode
    var sidebarWidth: CGFloat
    var lastActiveDates: [UUID: Date]
    var createdDates: [UUID: Date]
    var collapsedPinnedSpaces: Set<UUID>
    var expandedItems: Set<UUID>
    var selectedTabID: UUID?
    var style: LegacyWindowStyle

    private enum Key: String, CodingKey {
        case id, selectedSpaceID, sidebarMode, sidebarWidth, lastActiveDates, createdDates, selectedTabID, style
        case collapsedPinnedSpaces = "spacesWithCollapsedPinnedSections"
        case expandedItems
    }

    init(
        id: UUID, style: LegacyWindowStyle, selectedSpaceID: UUID, sidebarMode: SidebarMode,
        sidebarWidth: CGFloat, lastActiveDates: [UUID: Date], createdDates: [UUID: Date],
        collapsedPinnedSpaces: Set<UUID>, expandedItems: Set<UUID> = [], selectedTabID: UUID?
    ) {
        self.id = id
        self.style = style
        self.selectedSpaceID = selectedSpaceID
        self.sidebarMode = sidebarMode
        self.sidebarWidth = sidebarWidth
        self.lastActiveDates = lastActiveDates
        self.createdDates = createdDates
        self.collapsedPinnedSpaces = collapsedPinnedSpaces
        self.expandedItems = expandedItems
        self.selectedTabID = selectedTabID
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        id = try values.decode(UUID.self, forKey: .id)
        selectedSpaceID = try values.decode(UUID.self, forKey: .selectedSpaceID)
        sidebarMode = try values.decodeIfPresent(SidebarMode.self, forKey: .sidebarMode) ?? .anchored
        sidebarWidth =
            try values.decodeIfPresent(CGFloat.self, forKey: .sidebarWidth) ?? SidebarViewPreferences.defaultWidth
        func dates(_ key: Key) throws -> [UUID: Date] {
            let stored = try values.decodeIfPresent([String: Date].self, forKey: key) ?? [:]
            return Dictionary(stored.compactMap { id, date in UUID(uuidString: id).map { ($0, date) } }) { $1 }
        }
        lastActiveDates = try dates(.lastActiveDates)
        createdDates = try dates(.createdDates)
        collapsedPinnedSpaces = try values.decodeIfPresent(Set<UUID>.self, forKey: .collapsedPinnedSpaces) ?? []
        expandedItems = try values.decodeIfPresent(Set<UUID>.self, forKey: .expandedItems) ?? []
        selectedTabID = try values.decodeIfPresent(UUID.self, forKey: .selectedTabID)
        style = (try? values.decode(LegacyWindowStyle.self, forKey: .style)) ?? .standard(sidebarContext: .global)
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: Key.self)
        try values.encode(id, forKey: .id)
        try values.encode(selectedSpaceID, forKey: .selectedSpaceID)
        try values.encode(sidebarMode, forKey: .sidebarMode)
        try values.encode(sidebarWidth, forKey: .sidebarWidth)
        func stored(_ dates: [UUID: Date]) -> [String: Date] {
            Dictionary(uniqueKeysWithValues: dates.map { ($0.key.uuidString, $0.value) })
        }
        try values.encode(stored(lastActiveDates), forKey: .lastActiveDates)
        try values.encode(stored(createdDates), forKey: .createdDates)
        try values.encode(
            collapsedPinnedSpaces.sorted { $0.uuidString < $1.uuidString }, forKey: .collapsedPinnedSpaces)
        if !expandedItems.isEmpty {
            try values.encode(expandedItems.sorted { $0.uuidString < $1.uuidString }, forKey: .expandedItems)
        }
        try values.encodeIfPresent(selectedTabID, forKey: .selectedTabID)
        try values.encode(style, forKey: .style)
    }
}

struct LegacyWindowsFile: Decodable {
    static let version = 1

    var version = LegacyWindowsFile.version
    var sidebarViewPreferences: SidebarViewPreferences?
    var windows: [LegacyWindowRecord]
    var lastFocusedSpaceID: UUID?
}
