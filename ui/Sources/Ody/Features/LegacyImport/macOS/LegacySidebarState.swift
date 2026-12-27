import Foundation
import ODK
import OdyApplication
import OdyDomain

struct SidebarTree {
    private(set) var items: [UUID: SidebarItem] = [:]
    private(set) var rootIDs: [UUID] = []

    init() {}

    init(rootIDs: [UUID], items: [SidebarItem]) {
        self.rootIDs = rootIDs
        self.items = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    subscript(id: UUID) -> SidebarItem? { items[id] }

    func tab(_ id: UUID) -> SidebarTab? { items[id]?.tab }

    func folder(_ id: UUID) -> SidebarFolder? { items[id]?.folder }

    func rootID(of id: UUID) -> UUID? {
        guard var item = items[id] else { return nil }
        while let parentID = item.parentID, let parent = items[parentID] { item = parent }
        return item.id
    }

    func descendants(of id: UUID) -> [SidebarItem] {
        (items[id]?.childIDs ?? []).flatMap { childID in
            items[childID].map { [$0] + descendants(of: childID) } ?? []
        }
    }

    func tabs(under id: UUID) -> [SidebarTab] { descendants(of: id).compactMap(\.tab) }
}

struct SidebarState {
    var profiles: [SidebarProfile] = []
    var spaces: [SidebarSpace] = []
    var tree = SidebarTree()
    var archive: [SidebarArchivedTab] = []
    var containers: [SidebarContainerType: SidebarSpace] = [:]

    func profile(_ id: UUID) -> SidebarProfile? { profiles.first { $0.id == id } }

    var tabCount: Int { tree.items.values.filter { $0.tab != nil }.count }

    func space(_ id: UUID) -> SidebarSpace? { allSpaces.first { $0.id == id } }

    var allSpaces: [SidebarSpace] { spaces + containers.values }

    func isGlobal(_ spaceID: UUID) -> Bool { spaces.contains { $0.id == spaceID } }
}

struct LittleBrowserState: Codable {
    enum ModalState: Codable { case initial, presented }

    var session: LittleBrowserSession
    var profile: UUID
    var shouldShowProfileIndicators: Bool
    var modalState: ModalState
    var downloads = LittleBrowserDownloads()
}

extension WindowStyle {
    var kind: WindowKind {
        switch self {
        case .standard(.global): .regular
        case .standard(.standalone): .standalone
        case .standard(.incognito): .incognito
        case .little: .little
        }
    }
}
