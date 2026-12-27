import OdyIdentity

package enum Expectation: Hashable, Sendable, Codable {
    case members(ParentID, [ItemID])
    case parent(ItemID, ParentID)
    case place(ItemID, in: ParentID, among: [ItemID])
    case contents(TabID, [ContentID])
    case layout(TabID, TabLayout?)
    case tabTitle(TabID, String?)
    case tabIcon(TabID, String?)
    case folderTitle(FolderID, String)
    case folderIcon(FolderID, String?)
    case spaceName(SpaceID, String)
    case spaceIcon(SpaceID, String?)
    case spaceTheme(SpaceID, WindowTheme?)

    package var subject: String {
        switch self {
        case .members(let parent, _): "members \(parent)"
        case .parent(let item, _): "parent \(item)"
        case .place(let item, _, _): "place \(item)"
        case .contents(let tab, _): "contents \(tab)"
        case .layout(let tab, _): "layout \(tab)"
        case .tabTitle(let tab, _): "title \(tab)"
        case .tabIcon(let tab, _): "icon \(tab)"
        case .folderTitle(let folder, _): "title \(folder)"
        case .folderIcon(let folder, _): "icon \(folder)"
        case .spaceName(let space, _): "name \(space)"
        case .spaceIcon(let space, _): "icon \(space)"
        case .spaceTheme(let space, _): "theme \(space)"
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
        case .place(let item, let parent, let siblings): keepsPlace(item, in: parent, among: siblings)
        case .contents(let tab, let contents): tabs[tab]?.contents.ids.elements == contents
        case .layout(let tab, let layout): tabs[tab].map { $0.layout == layout } ?? false
        case .tabTitle(let tab, let title): tabs[tab].map { $0.customTitle == title } ?? false
        case .tabIcon(let tab, let icon): tabs[tab].map { $0.icon == icon } ?? false
        case .folderTitle(let folder, let title): folders[folder]?.title == title
        case .folderIcon(let folder, let icon): folders[folder].map { $0.icon == icon } ?? false
        case .spaceName(let space, let name): spaces[space]?.name == name
        case .spaceIcon(let space, let icon): spaces[space].map { $0.icon == icon } ?? false
        case .spaceTheme(let space, let theme): spaces[space].map { $0.theme == theme } ?? false
        }
    }

    private func keepsPlace(_ item: ItemID, in parent: ParentID, among siblings: [ItemID]) -> Bool {
        let now = Array(items(in: parent))
        guard parentByItem[item] == parent, let was = siblings.firstIndex(of: item),
            let index = now.firstIndex(of: item)
        else { return false }
        let before = Set(siblings[..<was])
        let after = Set(siblings[(was + 1)...])
        return !now[..<index].contains(where: after.contains) && !now[(index + 1)...].contains(where: before.contains)
    }
}
