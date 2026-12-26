#if DEBUG
    import Foundation

    enum ServiceStep: Decodable {
        case imports(action: String, file: String?, window: UUID?, profile: UUID?, index: Int?, name: String?)

        case previews(window: UUID, action: String, tab: UUID?, url: URL?)
        case liveFolders(window: UUID, action: String, folder: UUID?)

        static func handles(_ name: String) -> Bool { CodingKeys(stringValue: name) != nil }
    }
#endif
