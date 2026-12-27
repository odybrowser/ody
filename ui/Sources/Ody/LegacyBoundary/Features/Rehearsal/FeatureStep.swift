#if DEBUG
    import Foundation
    import OdyApplication

    enum FeatureStep: Decodable {
        case features(label: String)
        case command(window: UUID, command: WindowCommand)
        case commandStates(window: UUID, commands: [WindowCommand])
        case find(window: UUID, action: String, text: String?)
        case typeInBar(window: UUID, text: String)
        case submitBar(window: UUID)
        case switcher(window: UUID, action: String)
        case editTheme(window: UUID, space: UUID, action: String, hue: Double?)
        case themeCoding(file: String)
        case queryTracker(events: [String])
        case windowUndo(window: UUID, redo: Bool?)
        case peek(window: UUID, action: String)
        case little(window: UUID, action: String, space: UUID?)
        case littleRules
        case extensions(window: UUID, action: String, id: String?)
        case profiles(action: String, profile: UUID?, value: String?)
        case menu(window: UUID, item: String, perform: Bool?, tools: Bool?, collapse: Bool?)

        static func handles(_ name: String) -> Bool { CodingKeys(stringValue: name) != nil }
    }
#endif
