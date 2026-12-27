import OdyDomain
import OdyIdentity

package struct SpaceEntry: Identifiable, Hashable, Sendable {
    package let id: SpaceID
    package var name: String
    package var icon: String?
    package var profile: ProfileID
    package var theme: WindowTheme?
    package var isShared: Bool

    package init(
        id: SpaceID, name: String, icon: String?, profile: ProfileID, theme: WindowTheme?, isShared: Bool
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.profile = profile
        self.theme = theme
        self.isShared = isShared
    }
}
