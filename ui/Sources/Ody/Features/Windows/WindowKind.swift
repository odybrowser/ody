package enum WindowKind: String, Sendable, Codable {
    case regular
    case standalone
    case incognito
    case little

    package var sharesPages: Bool { self == .regular }
    package var isPrivate: Bool { self == .incognito }
    package var usesPopupBrowser: Bool { self == .little }
}
