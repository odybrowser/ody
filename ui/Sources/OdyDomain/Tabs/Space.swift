import OdyIdentity

package struct Space: Identifiable, Hashable, Sendable, Codable {
    package enum Surface: String, Hashable, Sendable, Codable {
        case standalone
        case little
        case incognito
    }

    package enum Scope: Hashable, Sendable, Codable {
        case shared
        case window(WindowID, Surface)
    }

    package let id: SpaceID
    package var name: String
    package var icon: String?
    package var theme: WindowTheme?
    package let scope: Scope

    package init(
        id: SpaceID, name: String, icon: String? = nil, theme: WindowTheme? = nil, scope: Scope = .shared
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.theme = theme
        self.scope = scope
    }

    package var isShared: Bool { scope == .shared }

    package var owningWindow: WindowID? {
        if case .window(let window, _) = scope { window } else { nil }
    }
}
