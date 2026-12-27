import Foundation
import ODK
import OdyApplication
import OdyDomain

struct LegacyTree {
    private(set) var items: [UUID: LegacyItem] = [:]
    private(set) var rootIDs: [UUID] = []

    init() {}

    init(rootIDs: [UUID], items: [LegacyItem]) {
        self.rootIDs = rootIDs
        self.items = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    subscript(id: UUID) -> LegacyItem? { items[id] }

    func tab(_ id: UUID) -> LegacyTab? { items[id]?.tab }

    func folder(_ id: UUID) -> LegacyFolder? { items[id]?.folder }

    func rootID(of id: UUID) -> UUID? {
        guard var item = items[id] else { return nil }
        while let parentID = item.parentID, let parent = items[parentID] { item = parent }
        return item.id
    }

    func descendants(of id: UUID) -> [LegacyItem] {
        (items[id]?.childIDs ?? []).flatMap { childID in
            items[childID].map { [$0] + descendants(of: childID) } ?? []
        }
    }

    func tabs(under id: UUID) -> [LegacyTab] { descendants(of: id).compactMap(\.tab) }
}

struct LegacySidebar {
    var profiles: [LegacyProfile] = []
    var spaces: [LegacySpace] = []
    var tree = LegacyTree()
    var archive: [LegacyArchivedTab] = []
    var containers: [LegacyContainer: LegacySpace] = [:]

    func profile(_ id: UUID) -> LegacyProfile? { profiles.first { $0.id == id } }

    var tabCount: Int { tree.items.values.filter { $0.tab != nil }.count }

    func space(_ id: UUID) -> LegacySpace? { allSpaces.first { $0.id == id } }

    var allSpaces: [LegacySpace] { spaces + containers.values }

    func isGlobal(_ spaceID: UUID) -> Bool { spaces.contains { $0.id == spaceID } }
}

struct LegacyLittleState: Codable {
    enum ModalState: Codable { case initial, presented }

    var session: LittleBrowserSession
    var profile: UUID
    var shouldShowProfileIndicators: Bool
    var modalState: ModalState
    var downloads = LittleBrowserDownloads()
}

extension LegacyWindowStyle {
    var kind: WindowKind {
        switch self {
        case .standard(.global): .regular
        case .standard(.standalone): .standalone
        case .standard(.incognito): .incognito
        case .little: .little
        }
    }
}
