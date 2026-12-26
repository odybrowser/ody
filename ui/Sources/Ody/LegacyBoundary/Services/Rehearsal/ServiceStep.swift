#if DEBUG
    import Foundation

    enum ServiceStep: Decodable {
        case imports(action: String, file: String?, window: UUID?, profile: UUID?, index: Int?, name: String?)

        case previews(window: UUID, action: String, tab: UUID?, url: URL?)
        case liveFolders(window: UUID, action: String, folder: UUID?)
        case media(window: UUID, action: String, page: UUID?, value: String?)
        case capture(window: UUID, action: String, value: String?)
        case updates(action: String, value: String?)

        static func handles(_ name: String) -> Bool { CodingKeys(stringValue: name) != nil }
    }
#endif
