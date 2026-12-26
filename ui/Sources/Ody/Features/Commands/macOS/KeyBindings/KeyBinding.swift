import Foundation

struct KeyBindableAction: Hashable, Codable {
    let identifier: String
    var name: String
}

struct KeyBinding: Codable, Equatable, Identifiable {
    enum State: Codable, Equatable {
        case valid(ARCKeyboardShortcut)
        case conflict(shortcut: ARCKeyboardShortcut, conflictingActions: Set<KeyBindableAction>)
        case unset
    }

    enum Source: String, Codable {
        case userDefined
        case `default`
    }

    enum Priority: String, Codable, CaseIterable {
        case low
        case promptAfterConsumedByWebView
        case overrideWebView
    }

    struct DefaultAttributes: Codable, Equatable {
        var shortcut: ARCKeyboardShortcut
        var priority: Priority
        var typeTravelTriggers: [String] = []
    }

    var action: KeyBindableAction
    var `default`: DefaultAttributes?
    var state: State
    var source: Source
    var priority: Priority

    var id: String { action.identifier }

    var shortcut: ARCKeyboardShortcut? {
        if case .valid(let shortcut) = state { shortcut } else { nil }
    }

    var unvalidatedShortcut: ARCKeyboardShortcut? {
        switch state {
        case .valid(let shortcut), .conflict(let shortcut, _): shortcut
        case .unset: nil
        }
    }

    var conflictingActions: Set<KeyBindableAction> {
        if case .conflict(_, let actions) = state { actions } else { [] }
    }
}

struct KeyBindingsState: Equatable {
    var bindings: [String: KeyBinding] = [:]
    var shortcutToBinding: [ARCKeyboardShortcut: KeyBinding] = [:]
    var priorityToShortcuts: [KeyBinding.Priority: Set<ARCKeyboardShortcut>] = [:]

    var userOverrides: [KeyBinding] {
        bindings.values.filter { $0.source == .userDefined }.sorted { $0.id < $1.id }
    }

    func shortcut(for identifier: String) -> ARCKeyboardShortcut? { bindings[identifier]?.shortcut }
}

struct StorableKeyBindings: Codable {
    var version = 1
    var userOverrides: [KeyBinding] = []
}
