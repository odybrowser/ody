#if DEBUG
    import Foundation

    enum SidebarStep: Decodable {
        case sidebar(label: String)
        case favorites(label: String, at: [Double]?)
        case rowCommand(window: UUID, name: String, id: UUID?, text: String?)
        case newFolder(window: UUID, items: [UUID], title: String?, as: String)
        case drag(window: UUID, item: UUID, members: [UUID]?, favorite: Bool?, to: DragSpot, label: String)
        case release(window: UUID, label: String)
        case drop(window: UUID, items: [UUID], favorite: Bool?, at: DropSpot, stored: Bool?, label: String)
        case storedCommand(window: UUID, name: String, id: UUID?, text: String?, label: String)

        static func handles(_ name: String) -> Bool { CodingKeys(stringValue: name) != nil }
    }
#endif
