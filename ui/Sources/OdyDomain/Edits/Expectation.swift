package enum Expectation: Hashable, Sendable, Codable {
    case members(ParentID, [ItemID])
    case parent(ItemID, ParentID)
    case contents(TabID, [ContentID])
    case layout(TabID, TabLayout?)
    case tabTitle(TabID, String?)
    case tabIcon(TabID, String?)
    case folderIcon(FolderID, String?)
    case spaceName(SpaceID, String)
    case spaceIcon(SpaceID, String?)

    package var subject: String {
        switch self {
        case .members(let parent, _): "members \(parent)"
        case .parent(let item, _): "parent \(item)"
        case .contents(let tab, _): "contents \(tab)"
        case .layout(let tab, _): "layout \(tab)"
        case .tabTitle(let tab, _): "title \(tab)"
        case .tabIcon(let tab, _): "icon \(tab)"
        case .folderIcon(let folder, _): "icon \(folder)"
        case .spaceName(let space, _): "name \(space)"
        case .spaceIcon(let space, _): "icon \(space)"
        }
    }
}

extension ContextRecords {
    func check(_ expectations: [Expectation]) throws(EditRejection) {
        for expectation in expectations where !holds(expectation) {
            throw EditRejection(.changedSince, expectation.subject)
        }
    }

    private func holds(_ expectation: Expectation) -> Bool {
        switch expectation {
        case .members(let parent, let items): membership[parent].map { Array($0) == items } ?? false
        case .parent(let item, let parent): parentByItem[item] == parent
        case .contents(let tab, let contents): tabs[tab]?.contents.ids.elements == contents
        case .layout(let tab, let layout): tabs[tab].map { $0.layout == layout } ?? false
        case .tabTitle(let tab, let title): tabs[tab].map { $0.customTitle == title } ?? false
        case .tabIcon(let tab, let icon): tabs[tab].map { $0.icon == icon } ?? false
        case .folderIcon(let folder, let icon): folders[folder].map { $0.icon == icon } ?? false
        case .spaceName(let space, let name): spaces[space]?.name == name
        case .spaceIcon(let space, let icon): spaces[space].map { $0.icon == icon } ?? false
        }
    }
}
