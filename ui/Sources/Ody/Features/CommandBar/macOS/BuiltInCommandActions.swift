import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

struct CommandActionFacts {
    struct Tab {
        let canReset: Bool
        let isFavorite: Bool?
    }

    var settingsShortcut: ARCKeyboardShortcut?
    var otherSpaces: [SpaceEntry] = []
    var movesTab = false
    var extensions: [ExtensionAction]?
    var tab: Tab?
    var hasSound = false
    var hasMuted = false
    var split: TabLayout.Orientation?
    var undo: UndoManager?
}

extension CommandBarActions {
    static func builtIn(for facts: CommandActionFacts) -> [CommandAction] {
        var actions: [CommandAction] = []

        actions += [
            CommandAction(
                id: "openSettings", kind: .openPreferencePane(.general), title: "Open Settings", icon: "gearshape",
                triggers: ["Settings", "Preferences", "Open Preferences"], shortcut: facts.settingsShortcut),
            CommandAction(
                id: "openGeneralPreferences", kind: .openPreferencePane(.general), title: "Open General Preferences",
                icon: "gearshape", triggers: ["General Settings", "Preferences", "Settings"]),
            CommandAction(
                id: "openProfilePreferences", kind: .openPreferencePane(.profiles), title: "Open Profile Preferences",
                icon: "person", triggers: ["Profiles", "Profile Settings", "Preferences"]),
            CommandAction(
                id: "editKeyboardShortcuts", kind: .openPreferencePane(.shortcuts), title: "Edit Keyboard Shortcuts",
                icon: "keyboard", triggers: ["Shortcuts", "Key Bindings", "Hotkeys", "Preferences"]),
            CommandAction(
                id: "openLinkPreferences", kind: .openPreferencePane(.links), title: "Open Link Preferences",
                icon: "macwindow.on.rectangle", triggers: ["Links", "Little Ody", "Peek", "Preferences"]),
            CommandAction(
                id: "openAdvancedPreferences", kind: .openPreferencePane(.advanced),
                title: "Open Advanced Preferences", icon: "slider.horizontal.3",
                triggers: ["Advanced Settings", "Preferences"]),
            CommandAction(
                id: "openSearchSettings", kind: .openChromiumSettings(.searchEngines), title: "Open Search Settings",
                icon: "magnifyingglass", triggers: ["Search Engine", "Site Search", "Default Search"]),
            CommandAction(
                id: "openPasswordManager", kind: .openChromiumSettings(.passwords), title: "Open Password Manager",
                icon: "key", triggers: ["Passwords", "Logins", "Saved Passwords"]),
            CommandAction(
                id: "openAirTrafficControl", kind: .openAirTrafficControl, title: "Open Air Traffic Control",
                icon: "airplane", triggers: ["Link Routing", "URL Routing", "Routes"]),
        ]

        for space in facts.otherSpaces {
            let id = space.id.rawValue
            let capsule = CommandAction.Capsule(title: space.name, icon: space.icon)
            actions.append(
                CommandAction(
                    id: "focusSpace:\(id.uuidString)", kind: .focusSpace(id), title: "Switch to",
                    capsule: capsule, icon: "rectangle.portrait",
                    triggers: ["Focus \(space.name)", "Go to \(space.name)", "Space \(space.name)", space.name]))
            if facts.movesTab {
                actions.append(
                    CommandAction(
                        id: "moveToSpace:\(id.uuidString)", kind: .moveToSpace(id),
                        title: "Move Tab to", capsule: capsule, icon: "arrow.right.square",
                        triggers: ["Move to \(space.name)", "Send to \(space.name)", space.name]))
            }
        }

        if let extensions = facts.extensions {
            actions.append(
                CommandAction(
                    id: "addExtension", kind: .addExtension, title: "Add Extension…", icon: "plus.circle",
                    triggers: [
                        "Install Extensions", "Extension Store", "Plugins", "Chrome Extensions", "Chrome Store",
                    ]))
            actions.append(
                CommandAction(
                    id: "manageExtensions", kind: .manageExtensions, title: "Manage Extensions…", icon: "puzzlepiece",
                    triggers: ["Manage Extensions", "Extensions", "Plugins", "Chrome Extensions"]))
            for ext in extensions where ext.isEnabled {
                actions.append(
                    CommandAction(
                        id: "extension:\(ext.id)", kind: .browserExtension(ext.id), title: ext.name,
                        icon: "puzzlepiece.extension", extensionIcon: ext.icon, triggers: ["Extension", ext.name]))
            }
        }

        if let tab = facts.tab {
            actions.append(
                CommandAction(
                    id: "renameCurrentTab", kind: .renameCurrentTab, title: "Rename Current Tab",
                    icon: "character.cursor.ibeam", triggers: ["Rename Tab", "Edit Tab Name"]))
            actions.append(
                CommandAction(
                    id: "duplicateCurrentTab", kind: .duplicateCurrentTab, title: "Duplicate Current Tab",
                    icon: "plus.square.on.square", triggers: ["Duplicate Tab", "Clone Tab"]))
            if tab.canReset {
                actions.append(
                    CommandAction(
                        id: "resetCurrentTab", kind: .resetCurrentTab, title: "Reset Current Tab",
                        icon: "arrow.counterclockwise", triggers: ["Reset Tab", "Reset Tab to Original URL"]))
            }
            if let isFavorite = tab.isFavorite {
                if isFavorite {
                    actions.append(
                        CommandAction(
                            id: "removeFromTopApps", kind: .removeFromFavorites, title: "Remove from Favorites",
                            icon: "star.slash", triggers: ["Unfavorite", "Unfavorite Tab", "Favorites"]))
                } else {
                    actions.append(
                        CommandAction(
                            id: "moveToTopApps", kind: .moveToFavorites, title: "Add to Favorites", icon: "star",
                            triggers: ["Favorite", "Favorite Tab", "Move to Favorites", "Top Apps"]))
                }
            }
        }

        if facts.hasSound {
            actions.append(
                CommandAction(
                    id: "muteAllTabs", kind: .muteAllTabs, title: "Mute All Tabs", icon: "speaker.slash",
                    triggers: ["Mute", "Silence Tabs", "Audio"]))
        }
        if facts.hasMuted {
            actions.append(
                CommandAction(
                    id: "unmuteAllTabs", kind: .unmuteAllTabs, title: "Unmute All Tabs", icon: "speaker.wave.2",
                    triggers: ["Unmute", "Audio"]))
        }

        if let split = facts.split {
            if split == .vertical {
                actions.append(
                    CommandAction(
                        id: "convertToHorizontalSplitView", kind: .convertToHorizontalSplitView,
                        title: "Convert to Horizontal Split View", icon: "rectangle.split.2x1",
                        triggers: ["Horizontal Split", "Rotate Split View", "Flip Split"]))
            } else {
                actions.append(
                    CommandAction(
                        id: "convertToVerticalSplitView", kind: .convertToVerticalSplitView,
                        title: "Convert to Vertical Split View", icon: "rectangle.split.1x2",
                        triggers: ["Vertical Split", "Rotate Split View", "Flip Split"]))
            }
        }

        if let undo = facts.undo {
            if undo.canUndo {
                let name = undo.undoActionName
                let title = name.isEmpty ? "Undo" : "Undo \(name)"
                actions.append(
                    CommandAction(
                        id: "undoAction", kind: .undoAction, title: title, icon: "arrow.uturn.backward",
                        triggers: ["Undo"], shortcut: ARCKeyboardShortcut(key: "z", modifiers: .command)))
            }
            if undo.canRedo {
                let name = undo.redoActionName
                let title = name.isEmpty ? "Redo" : "Redo \(name)"
                actions.append(
                    CommandAction(
                        id: "redoAction", kind: .redoAction, title: title, icon: "arrow.uturn.forward",
                        triggers: ["Redo"], shortcut: ARCKeyboardShortcut(key: "z", modifiers: [.command, .shift])))
            }
        }

        return actions
    }
}
