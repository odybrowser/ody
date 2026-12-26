#if DEBUG
    import Foundation

    enum ServiceStep: Decodable {
        case imports(action: String, file: String?, window: UUID?, profile: UUID?, index: Int?, name: String?)

        static func handles(_ name: String) -> Bool { CodingKeys(stringValue: name) != nil }
    }
#endif
