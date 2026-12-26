#if DEBUG
    import Foundation

    enum SidebarStep: Decodable {
        case sidebar(label: String)
        case favorites(label: String, at: [Double]?)
        case rowCommand(window: UUID, name: String, id: UUID?, text: String?)
        case newFolder(window: UUID, items: [UUID], title: String?, as: String)

        static func handles(_ name: String) -> Bool { CodingKeys(stringValue: name) != nil }
    }
#endif
