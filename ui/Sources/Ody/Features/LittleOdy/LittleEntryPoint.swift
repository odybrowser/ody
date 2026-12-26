import Foundation

package enum LittleBrowserEntryPoint: Equatable, Codable, Sendable {
    case mainMenu
    case globalHotkey
    case externalLink(URL)
    case internalLink(URL)
    case browserPopup

    private enum Key: String, CodingKey { case mainMenu, globalHotkey, externalLink, internalLink, browserPopup }

    package var url: URL? {
        switch self {
        case .externalLink(let url), .internalLink(let url): url
        case .mainMenu, .globalHotkey, .browserPopup: nil
        }
    }

    package var showsTip: Bool {
        switch self {
        case .externalLink, .mainMenu: true
        case .globalHotkey, .internalLink, .browserPopup: false
        }
    }

    package var anchorsOnPointer: Bool {
        switch self {
        case .externalLink, .internalLink, .browserPopup: true
        case .mainMenu, .globalHotkey: false
        }
    }

    package init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        switch values.allKeys.first {
        case .mainMenu: self = .mainMenu
        case .globalHotkey: self = .globalHotkey
        case .externalLink: self = .externalLink(try values.decode(URL.self, forKey: .externalLink))
        case .internalLink: self = .internalLink(try values.decode(URL.self, forKey: .internalLink))
        case .browserPopup: self = .browserPopup
        case nil:
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "no entry point"))
        }
    }

    package func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: Key.self)
        switch self {
        case .mainMenu: try values.encode(true, forKey: .mainMenu)
        case .globalHotkey: try values.encode(true, forKey: .externalLink)
        case .externalLink(let url): try values.encode(url, forKey: .externalLink)
        case .internalLink(let url): try values.encode(url, forKey: .internalLink)
        case .browserPopup: try values.encode(true, forKey: .browserPopup)
        }
    }
}
