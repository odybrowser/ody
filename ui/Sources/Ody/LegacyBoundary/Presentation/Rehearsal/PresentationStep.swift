#if DEBUG
    import Foundation
    import OdyApplication

    enum PresentationStep: Decodable {
        case presentation(label: String)
        case previewPanes(window: UUID, shares: [Double], stored: Bool?)
        case commitPanes(window: UUID, stored: Bool?)
        case cancelPanes(window: UUID, stored: Bool?)
        case expandPane(window: UUID)
        case showStored(window: UUID, content: UUID?)
        case settleStored(window: UUID)
        case commandBar(window: UUID, open: Bool)
        case focusPane(window: UUID, index: Int)
        case requestFocus(window: UUID, reason: FocusReason)
        case closePeek(window: UUID)

        static func handles(_ name: String) -> Bool { CodingKeys(stringValue: name) != nil }
    }
#endif
