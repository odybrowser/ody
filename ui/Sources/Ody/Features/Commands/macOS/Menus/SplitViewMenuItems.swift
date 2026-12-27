import AppKit
import OdyApplication
import OdyDomain

@MainActor
struct SplitViewMenuItems: MenuBuilding {
    func add(to view: NSMenu) {
        view.addItem(
            item(
                "Add Split View", .panes(.add), key: "=",
                modifiers: [.control, .shift], id: "addSplitView", priority: .promptAfterConsumedByWebView
            ).typeTravel(
                "addSplitView", icon: "square.split.2x1",
                triggers: ["Add Split View", "Split View", "Create Split View Pane", "New Split View", "Split"]))
        view.addItem(
            item(
                "Close this Split Pane", .panes(.closeFocused), key: "-",
                modifiers: [.control, .shift], id: "removeSplitView", priority: .promptAfterConsumedByWebView
            ).typeTravel("removeSplitView", icon: "xmark.square", triggers: ["Close Split View"]))
        view.addItem(
            item(
                "Separate Page from Split View", .panes(.separateFocused),
                id: "separateTabFromSplitView"
            ).typeTravel(
                "separateTabFromSplitView", icon: "scissors",
                triggers: ["Separate from split view", "separate tab"]))
        view.addItem(
            item("Expand Current Split", .panes(.maximizeFocused))
                .typeTravel(
                    "expandSplitViewPane", icon: "arrow.up.left.and.arrow.down.right",
                    triggers: ["Expand", "Expand Split View", "Maximize"]))
        var panes = (1...Tab.contentLimit).map { position in
            let pane = item(
                "Switch to Split View \(position)", .panes(.focus(position - 1)),
                key: "\(position)", modifiers: [.control, .shift], id: "switchToWindowPane\(position)")
            return pane
        }
        panes.append(
            item(
                "Switch to next Split View", .panes(.focusNext),
                key: "]", modifiers: [.control, .shift], id: "switchToNextWindowPane"))
        panes.append(
            item(
                "Switch to previous Split View", .panes(.focusPrevious),
                key: "[", modifiers: [.control, .shift], id: "switchToPreviousWindowPane"))
        for pane in panes {
            pane.isHidden = true
            pane.allowsKeyEquivalentWhenHidden = true
            view.addItem(pane)
        }
    }
}
