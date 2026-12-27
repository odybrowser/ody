import AppKit
import OdyApplication

@MainActor
struct TabsMenu: MenuBuilding {
    private static let lastTabTag = 9

    func add(to menu: NSMenu) {
        let tabs = submenu("Tabs", in: menu)
        tabs.addItem(newTabItem())
        tabs.addItem(
            item(
                "Pin/Unpin Tab", .tabs(.togglePin), key: "d", id: "pinTab",
                priority: .promptAfterConsumedByWebView
            ).typeTravel("pinTab", icon: "pin", triggers: ["save", "Pin Tab", "Unpin Tab"]))
        let expandPeek = item(
            "Expand Peek", .peek(.expand), key: "o", id: "openTabIn",
            priority: .promptAfterConsumedByWebView)
        expandPeek.allowsKeyEquivalentWhenHidden = true
        tabs.addItem(expandPeek)
        tabs.addItem(
            item("New Folder…", .outline(.newFolder), id: "newFolder")
                .typeTravel("newFolder", icon: "folder.badge.plus", triggers: ["Create New Folder"]))
        tabs.addItem(.separator())
        let next = WindowCommand.tabs(.selectNext)
        let previous = WindowCommand.tabs(.selectPrevious)
        tabs.addItem(
            item(
                "Next Tab", next, key: "\u{F701}", modifiers: [.command, .option], id: "selectNextTab",
                priority: .overrideWebView
            ).typeTravel("nextTab", icon: "arrow.right"))
        tabs.addItem(
            item(
                "Previous Tab", previous, key: "\u{F700}", modifiers: [.command, .option], id: "selectPreviousTab",
                priority: .overrideWebView
            ).typeTravel("previousTab", icon: "arrow.left"))
        var hidden = [
            item(
                "Tab Switcher (forward)", .tabs(.cycleRecent(forward: true)), key: "\t",
                modifiers: .control, id: SwitcherShortcut.next, priority: .overrideWebView),
            item(
                "Tab Switcher (backward)", .tabs(.cycleRecent(forward: false)),
                key: "\u{19}", modifiers: [.control, .shift], id: SwitcherShortcut.previous,
                priority: .overrideWebView),
            item("Next Tab", next, key: "}", id: "nextTab"),
            item("Previous Tab", previous, key: "{", id: "previousTab"),
            item(
                "Show Little Ody “Open In” Menu", .little(.showMoveMenu), key: "o",
                modifiers: [.command, .shift], id: "showLittleArcOpenInMenu"),
            item(
                "Collapse All Folders", .outline(.setAllFoldersExpanded(false)),
                id: "collapseAllFolders"),
            item(
                "Expand All Folders", .outline(.setAllFoldersExpanded(true)), id: "expandAllFolders"),
            item("Duplicate", .tabs(.duplicate), id: "duplicate"),
            item("Rename Current Item", .tabs(.rename), id: "rename"),
            item("Reset Tab to Original URL", .tabs(.reset), id: "resetTab"),
            item(
                "Open Extensions", .extensions(.openPicker), key: "e",
                id: "openExtensionsPicker"),
        ]
        for position in 1...Self.lastTabTag {
            let go = item(
                position == Self.lastTabTag ? "Go to last Sidebar Item" : "Go to Sidebar Item \(position)",
                position == Self.lastTabTag ? .tabs(.selectLast) : .tabs(.select(position - 1)), key: "\(position)",
                id: "item\(position)")
            hidden.append(go)
        }
        hidden.append(
            item("Favorite Tab", .tabs(.toggleFavorite)).typeTravel(
                "favoriteTab", icon: "star", triggers: ["Favorite", "Unfavorite Tab"], allowWhenHidden: true))
        for item in hidden {
            item.isHidden = true
            item.allowsKeyEquivalentWhenHidden = true
            tabs.addItem(item)
        }
        tabs.addItem(
            item(
                "Reveal Tab in Sidebar", .outline(.revealCurrentTab),
                id: "revealTabInSidebar"
            ).typeTravel(
                "revealTabInSidebar", icon: "arrow.left.circle",
                triggers: ["Show Tab in Sidebar", "Reveal in Sidebar", "Go to Current Tab"]))
        tabs.addItem(.separator())
        tabs.addItem(
            item(
                "Clear Today", .tabs(.clearUnpinned), key: "k",
                modifiers: [.command, .shift], id: "clearExplore"
            ).typeTravel(
                "clearUnpinnedTabs", icon: "bubbles.and.sparkles",
                triggers: ["Close Unpinned Tabs", "Clear Tabs", "Clear Today", "Clear Unpinned Tabs"]))
        tabs.addItem(
            item(
                "Reset all tabs in this Space", .tabs(.resetPinned),
                id: "resetSpace"
            ).typeTravel("expandPinnedTabs", icon: "arrow.backward.to.line"))
    }
}
