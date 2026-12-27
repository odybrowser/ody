import Foundation

package struct SidebarViewPreferences: Codable {
    package static let defaultWidth: CGFloat = 241

    package var sidebarMode = SidebarMode.anchored
    package var sidebarWidth = defaultWidth

    package init() {}

    package init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        sidebarMode = try values.decode(SidebarMode.self, forKey: .sidebarMode)
        sidebarWidth = try values.decodeIfPresent(CGFloat.self, forKey: .sidebarWidth) ?? Self.defaultWidth
    }
}
