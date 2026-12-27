import AppKit
import OdyApplication

@MainActor
struct EditMenu: MenuBuilding {
    func add(to menu: NSMenu) {
        let edit = submenu("Edit", in: menu)
        edit.addItem(item("Undo", Selector(("undo:")), key: "z"))
        edit.addItem(item("Redo", Selector(("redo:")), key: "z", modifiers: [.command, .shift]))
        edit.addItem(.separator())
        edit.addItem(item("Cut", #selector(NSText.cut(_:)), key: "x").typeTravel("cut", icon: "scissors"))
        edit.addItem(item("Copy", #selector(NSText.copy(_:)), key: "c").typeTravel("copy", icon: "doc.on.doc"))
        edit.addItem(
            item(
                "Copy URL", .navigation(.copyURL), key: "c",
                modifiers: [.command, .shift], id: "copyCurrentURL", priority: .overrideWebView
            ).typeTravel("copyCurrentURL", icon: "doc.on.doc", triggers: ["Copy URL", "Copy Link"]))
        edit.addItem(
            item(
                "Copy URL as Markdown", .navigation(.copyURLAsMarkdown), key: "c",
                modifiers: [.command, .shift, .option], id: "copyCurrentURLMarkdown", priority: .overrideWebView
            ).typeTravel(
                "copyCurrentURLAsMarkdown", icon: "doc.on.doc",
                triggers: ["Copy Link as Markdown", "Copy Markdown"]))
        edit.addItem(
            item(
                "Copy URL as Quote", .navigation(.copyURLAsQuote), key: "c",
                modifiers: [.command, .shift, .control], id: "copyCurrentURLAsQuote", priority: .overrideWebView
            ).typeTravel(
                "copyCurrentURLAsQuote", icon: "quote.bubble",
                triggers: ["Copy URL as Quote", "Copy Quote", "Copy Link to Highlight"]))
        edit.addItem(item("Paste", #selector(NSText.paste(_:)), key: "v").typeTravel("paste", icon: "list.clipboard"))
        edit.addItem(
            item(
                "Paste and Match Style", #selector(NSTextView.pasteAsPlainText(_:)), key: "v",
                modifiers: [.command, .shift], id: "pasteAndMatchStyle"
            ).typeTravel("pasteAndMatchStyle", icon: "list.clipboard", triggers: ["Paste Without Formatting"]))
        edit.addItem(item("Delete", #selector(NSText.delete(_:))))
        edit.addItem(
            item("Select All", #selector(NSText.selectAll(_:)), key: "a")
                .typeTravel("selectAll", icon: "square.grid.2x2.fill"))
        edit.addItem(.separator())
        FindMenu().add(to: edit)
        TextMenus().add(to: edit)
    }
}
