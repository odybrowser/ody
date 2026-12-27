import AppKit
import OdyApplication

@MainActor
struct FindMenu: MenuBuilding {
    func add(to edit: NSMenu) {
        let find = submenu("Find", in: edit)
        let findAction = #selector(BrowserWindowController.performFindCommand(_:))
        let findCommands: [NSTextFinder.Action: FindCommand] = [
            .showFindInterface: .show, .nextMatch: .next, .previousMatch: .previous, .setSearchString: .useSelection,
        ]
        let findItems: [(String, String, NSEvent.ModifierFlags, String, NSTextFinder.Action?, String, [String])] = [
            ("Find…", "f", .command, "find", .showFindInterface, "magnifyingglass", ["Find in Page"]),
            (
                "Find and Replace", "f", [.command, .option], "findAndReplace", .showReplaceInterface,
                "magnifyingglass",
                []
            ),
            ("Find Next", "g", .command, "findNext", .nextMatch, "arrow.right", ["Next"]),
            ("Find Previous", "g", [.command, .shift], "findPrevious", .previousMatch, "arrow.left", ["Previous"]),
            (
                "Use Selection to Find", "", .command, "useSelectionForFind", .setSearchString, "magnifyingglass",
                ["Find Selection", "Find Selected"]
            ),
            (
                "Jump to Selection", "j", .command, "jumpToSelection", nil, "arrow.turn.right.down",
                ["Jump to Selected", "Selection"]
            ),
        ]
        for (title, key, modifiers, id, action, icon, triggers) in findItems {
            let findItem = item(title, findAction, key: key, modifiers: modifiers, id: id)
                .typeTravel(id, icon: icon, triggers: triggers)
            findItem.tag = action?.rawValue ?? 0
            findItem.windowCommand = action.flatMap { findCommands[$0] }.map { .find($0) }
            find.addItem(findItem)
        }
    }
}
