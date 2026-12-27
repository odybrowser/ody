import Foundation
import OdyIdentity

package enum MuteSetting: String, Hashable, Sendable, Codable {
    case muted
    case audible
}

package struct Content: Identifiable, Hashable, Sendable, Codable {
    package let id: ContentID
    package var address: URL?
    package var title: String
    package var mute: MuteSetting?
    package var session: SessionLink?
    package var opener: ContentID?
    package var shownBeforeCreation: ContentID?

    package init(
        id: ContentID, address: URL? = nil, title: String = "", mute: MuteSetting? = nil,
        session: SessionLink? = nil, opener: ContentID? = nil, shownBeforeCreation: ContentID? = nil
    ) {
        self.id = id
        self.address = address
        self.title = title
        self.mute = mute
        self.session = session
        self.opener = opener
        self.shownBeforeCreation = shownBeforeCreation
    }

    package func isAt(_ other: URL?) -> Bool {
        guard let address, let other else { return false }
        return Self.comparable(address) == Self.comparable(other)
    }

    private static func comparable(_ url: URL) -> String {
        let text = url.absoluteString
        return url.path().count <= 1 && text.hasSuffix("/") ? String(text.dropLast()) : text
    }
}
