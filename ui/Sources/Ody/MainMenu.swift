import AppKit
import OdyApplication

@MainActor
final class MainMenu {
    static let lastTabTag = 9
    private let extensionsMenu = ExtensionsMenu()
    private var keyBindingMenuManager: KeyBindingMenuManager?
    private var spacesMainMenuProvider: SpacesMainMenuProvider?

    func install(in application: NSApplication, store: SidebarStore) {
        let menu = NSMenu()
        let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody"

        let app = submenu(appName, in: menu)
        app.addItem(
            item("About \(appName)", #selector(ApplicationDelegate.showAbout(_:)))
                .typeTravel("aboutArc", icon: "book.closed"))
        app.addItem(.separator())
        app.addItem(
            item("Settings…", #selector(ApplicationDelegate.showPreferences(_:)), key: ",", id: "viewPreferences"))
        app.addItem(
            item("Set as Default Browser", #selector(ApplicationDelegate.setAsDefaultBrowser(_:)), key: "♡")
                .typeTravel("defaultBrowser", icon: "heart", triggers: ["Default Browser"]))
        app.addItem(.separator())
        app.addItem(item("Import from Another Browser…", #selector(ApplicationDelegate.importBrowserData(_:))))
        app.addItem(
            item("Check for Updates…", #selector(ApplicationDelegate.checkForUpdates(_:)))
                .typeTravel("checkForUpdates", icon: "sparkles", triggers: ["Download", "Update", "Check for Updates"]))
        app.addItem(.separator())
        application.servicesMenu = submenu("Services", in: app)
        app.addItem(.separator())
        app.addItem(
            item(
                "Hide \(appName)", #selector(NSApplication.hide(_:)), key: "h", id: "hideArc",
                priority: .overrideWebView
            ).typeTravel("hideArc", icon: "macwindow", triggers: ["Hide \(appName)", "Hide Arc"]))
        app.addItem(
            item(
                "Hide Other Windows", #selector(NSApplication.hideOtherApplications(_:)), key: "h",
                modifiers: [.command, .option], id: "hideOthers"
            ).typeTravel("hideOthers", icon: "macwindow", triggers: ["Hide Others"]))
        app.addItem(
            item("Show All", #selector(NSApplication.unhideAllApplications(_:)))
                .typeTravel("showAll", icon: "book"))
        app.addItem(.separator())
        app.addItem(
            item(
                "Quit \(appName)", #selector(ApplicationDelegate.quit(_:)), key: "q", id: "quitArc",
                priority: .overrideWebView
            ).typeTravel("quitArc", icon: "hand.wave", triggers: ["Quit App"]))

        let file = submenu("File", in: menu)
        let newTab = {
            self.item(
                "New Tab…", .commandBar(.newTab), key: "t", id: "newTab",
                priority: .overrideWebView)
        }
        file.addItem(newTab())
        file.addItem(
            item(
                "New Window", #selector(ApplicationDelegate.newWindow(_:)), key: "n", id: "newWindow",
                priority: .overrideWebView
            ).typeTravel(
                "newWindow", icon: "plus.rectangle", triggers: ["Create Window", "Copy Window", "Duplicate Window"]))
        file.addItem(
            item(
                "Blank Window", #selector(ApplicationDelegate.blankWindow(_:)), key: "n",
                modifiers: [.command, .control], id: "newBlankWindow"
            ).typeTravel("blankWindow", icon: "macwindow.on.rectangle", triggers: ["Create Window"]))
        file.addItem(
            item(
                "New Incognito Window", #selector(ApplicationDelegate.newIncognitoWindow(_:)), key: "n",
                modifiers: [.command, .shift], id: "newIncognitoWindow", priority: .overrideWebView
            ).typeTravel(
                "newIncognitoWindow", icon: "macwindow.on.rectangle",
                triggers: ["Create Incognito Window", "New Private Window", "Incognito"]))
        file.addItem(
            item(
                "New Little Ody Window", #selector(ApplicationDelegate.newLittleBrowserWindow(_:)), key: "n",
                modifiers: [.command, .option], id: "showLittleArc", priority: .overrideWebView
            ).typeTravel(
                "newLittleBrowserWindow", icon: "macwindow.on.rectangle",
                triggers: ["Quick Lookup", "Mini Window", "Floating Window", "Little Arc"]))
        file.addItem(
            item(
                "Restore Last Closed Tab", .tabs(.restoreLastClosed), key: "t",
                modifiers: [.command, .shift], id: "reopenLastClosedTab", priority: .overrideWebView
            ).typeTravel("reopenClosedTab", icon: "arrow.uturn.backward", triggers: ["Reopen Closed Tab"]))
        file.addItem(.separator())
        file.addItem(
            item(
                "Open Command Bar", .commandBar(.location), key: "l", id: "addressBar",
                priority: .overrideWebView))
        file.addItem(.separator())
        file.addItem(
            item("New Profile", .spaces(.newProfile))
                .typeTravel("newProfile", icon: "person.fill", triggers: ["Profile"]))
        file.addItem(.separator())
        file.addItem(
            item(
                "Close Window", #selector(NSWindow.closeWindow(_:)), key: "w", modifiers: [.command, .shift],
                id: "closeWindow", priority: .overrideWebView
            ).typeTravel("closeWindow", icon: "xmark.circle", triggers: ["Exit Window"]))
        file.addItem(
            item(
                "Archive Tab", .tabs(.close), key: "w", id: "archiveTab",
                priority: .overrideWebView
            ).typeTravel("archiveTab", icon: "archivebox", triggers: ["Exit Tab", "Unload", "Deselect", "Close"]))
        file.addItem(.separator())
        file.addItem(
            item("Share…", .navigation(.share), id: "share")
                .typeTravel("share", icon: "square.and.arrow.up", title: "Share URL", triggers: ["Share"]))
        file.addItem(
            item(
                "Capture…", .capture(.region), key: "2",
                modifiers: [.command, .shift], id: "capturePage", priority: .overrideWebView
            )
            .typeTravel("capturePage", icon: "camera", triggers: ["Screenshot", "Snapshot", "Cut Out"]))
        file.addItem(
            item("Capture Full Page", .capture(.fullPage), id: "captureFullPage")
                .typeTravel(
                    "captureFullPage", icon: "newspaper",
                    triggers: [
                        "Full Page Capture", "Capture Entire Page", "Screenshot Full Page", "Capture Full Page",
                        "Screenshot",
                    ]))
        file.addItem(
            item(
                "Capture in Portrait Mode", .capture(.portrait),
                id: "capturePrettyScreenshot"
            ).typeTravel("capturePrettyScreenshot", icon: "camera.macro", triggers: ["Capture Portrait", "Screenshot"]))
        file.addItem(
            item(
                "Save Page As", .navigation(.savePage), key: "s",
                modifiers: [.command, .shift], id: "savePageAs"
            ).typeTravel("save", icon: "square.and.arrow.down", triggers: ["Save Page", "Save File"]))
        file.addItem(
            item(
                "Print", .navigation(.print), key: "p", id: "printPage",
                priority: .promptAfterConsumedByWebView
            ).typeTravel("printPage", icon: "printer", triggers: ["Print Page"]))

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
        let find = submenu("Find", in: edit)
        let findAction = #selector(BrowserWindowController.performWindowCommand(_:))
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
        let spelling = submenu("Spelling and Grammar", in: edit)
        spelling.addItem(item("Show Spelling and Grammar", #selector(NSText.showGuessPanel(_:)), key: ":"))
        spelling.addItem(item("Check Document Now", #selector(NSText.checkSpelling(_:)), key: ";"))
        spelling.addItem(.separator())
        spelling.addItem(
            item("Check Spelling While Typing", #selector(NSTextView.toggleContinuousSpellChecking(_:))))
        spelling.addItem(item("Check Grammar With Spelling", #selector(NSTextView.toggleGrammarChecking(_:))))
        spelling.addItem(
            item("Correct Spelling Automatically", #selector(NSTextView.toggleAutomaticSpellingCorrection(_:))))
        let substitutions = submenu("Substitutions", in: edit)
        substitutions.addItem(item("Show Substitutions", #selector(NSTextView.orderFrontSubstitutionsPanel(_:))))
        substitutions.addItem(.separator())
        substitutions.addItem(item("Smart Copy/Paste", #selector(NSTextView.toggleSmartInsertDelete(_:))))
        substitutions.addItem(item("Smart Quotes", #selector(NSTextView.toggleAutomaticQuoteSubstitution(_:))))
        substitutions.addItem(item("Smart Dashes", #selector(NSTextView.toggleAutomaticDashSubstitution(_:))))
        substitutions.addItem(item("Smart Links", #selector(NSTextView.toggleAutomaticLinkDetection(_:))))
        substitutions.addItem(item("Data Detectors", #selector(NSTextView.toggleAutomaticDataDetection(_:))))
        substitutions.addItem(item("Text Replacement", #selector(NSTextView.toggleAutomaticTextReplacement(_:))))
        let transformations = submenu("Transformations", in: edit)
        transformations.addItem(item("Make Upper Case", #selector(NSResponder.uppercaseWord(_:))))
        transformations.addItem(item("Make Lower Case", #selector(NSResponder.lowercaseWord(_:))))
        transformations.addItem(item("Capitalize", #selector(NSResponder.capitalizeWord(_:))))
        let speech = submenu("Speech", in: edit)
        speech.addItem(item("Start Speaking", #selector(NSTextView.startSpeaking(_:))))
        speech.addItem(item("Stop Speaking", #selector(NSTextView.stopSpeaking(_:))))
        let font = submenu("Font", in: submenu("Format", in: edit))
        let bold = item("Bold", #selector(NSFontManager.addFontTrait(_:)), key: "b")
        bold.tag = Int(NSFontTraitMask.boldFontMask.rawValue)
        let italic = item("Italic", #selector(NSFontManager.addFontTrait(_:)), key: "i")
        italic.tag = Int(NSFontTraitMask.italicFontMask.rawValue)
        for trait in [bold, italic] {
            trait.target = NSFontManager.shared
            font.addItem(trait)
        }
        font.addItem(item("Underline", #selector(NSText.underline(_:)), key: "u"))

        let view = submenu("View", in: menu)
        let appearance = submenu("Appearance", in: view)
        let header = NSMenuItem(title: "Websites will use:", action: nil, keyEquivalent: "")
        header.isEnabled = false
        appearance.addItem(header)
        appearance.addItem(
            item("Automatic", #selector(ApplicationDelegate.setAutomaticAppearance(_:))).typeTravel(
                "automaticMode", icon: "sparkles", title: "Switch to Automatic Appearance",
                triggers: ["Switch to Automatic Appearance", "Switch Automatic Mode", "Automatic Mode"]))
        appearance.addItem(
            item("Light", #selector(ApplicationDelegate.setLightAppearance(_:))).typeTravel(
                "lightMode", icon: "sun.max", title: "Switch to Light Mode",
                triggers: ["Switch to Light Mode", "Switch Light Mode", "Light Mode"]))
        appearance.addItem(
            item("Dark", #selector(ApplicationDelegate.setDarkAppearance(_:))).typeTravel(
                "darkMode", icon: "moon.stars.fill", title: "Switch to Dark Mode",
                triggers: ["Switch to Dark Mode", "Switch Dark Mode", "Dark Mode", "Night Mode"]))
        view.addItem(.separator())
        view.addItem(
            item(
                "Show/Hide Sidebar", .outline(.toggleSidebar), key: "s",
                id: "showSidebar", priority: .promptAfterConsumedByWebView
            ).typeTravel(
                "toggleSidebar", icon: "sidebar.left", triggers: ["Toggle Sidebar", "Show Sidebar", "Hide Sidebar"],
                bump: 0.5))
        view.addItem(
            item(
                "Show/Hide Toolbar", #selector(ApplicationDelegate.toggleToolbar(_:)), key: "d",
                modifiers: [.command, .shift], id: "toggleToolbar", priority: .promptAfterConsumedByWebView
            ).typeTravel(
                "toggleToolbar", icon: "rectangle.topthird.inset.filled",
                triggers: ["Toggle Hide Show Toolbar", "Show Toolbar", "Hide Toolbar"]))
        view.addItem(
            item("Collapse Pinned Tabs", .outline(.togglePinnedSection)).typeTravel(
                "collapsePinnedSection", icon: "chevron.right",
                triggers: [
                    "Collapse Pinned Tabs", "Expand Pinned Tabs", "Hide Pinned Tabs", "Show Pinned Tabs",
                    "Pinned",
                ]))
        let reveal = item(
            "Reveal Current Tab", .outline(.focusSidebar), key: " ", modifiers: .control,
            id: "focusSidebar", priority: .promptAfterConsumedByWebView
        ).typeTravel("focusSidebar", icon: "sidebar.left", bump: 0.5, allowWhenHidden: true)
        reveal.isHidden = true
        reveal.allowsKeyEquivalentWhenHidden = true
        view.addItem(reveal)
        view.addItem(.separator())
        view.addItem(
            item("Stop Loading", .navigation(.stop), key: ".", id: "stopLoading"))
        view.addItem(
            item("Refresh the Page", .navigation(.reload), key: "r", id: "reloadPage")
                .typeTravel("reloadPage", icon: "arrow.clockwise", triggers: ["Reload Page"]))
        view.addItem(
            item(
                "Force Refresh the Page", .navigation(.forceReload), key: "r",
                modifiers: [.command, .shift], id: "forceReloadPage"
            ).typeTravel("forceReloadPage", icon: "arrow.clockwise", triggers: ["Force Reload", "Force Refresh"]))
        view.addItem(
            item(
                "Clear Cookies and Refresh", .navigation(.clearCookiesAndRefresh),
                id: "clearCookies"
            ).typeTravel("clearCookies", icon: "trash", triggers: ["Clear Cookies"]))
        view.addItem(
            item("Clear Cache and Refresh", .navigation(.clearCacheAndRefresh))
                .typeTravel("clearCache", icon: "trash", triggers: ["Clear Cache"]))
        view.addItem(.separator())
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
        var panes = (1...SidebarSplitViewData.maxNumberSplit).map { position in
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

        view.addItem(.separator())
        let zoomIn = WindowCommand.navigation(.zoom(.in))
        let zoomOut = WindowCommand.navigation(.zoom(.out))
        let zoomAlternates = [
            item("Zoom In", zoomIn, key: "="), item("Zoom Out", zoomOut, key: "-", modifiers: [.command, .shift]),
        ]
        for alternate in zoomAlternates {
            alternate.isHidden = true
            alternate.allowsKeyEquivalentWhenHidden = true
        }
        view.addItem(
            item("Zoom to Actual Size", .navigation(.zoom(.reset)), key: "0", id: "resetZoom")
                .typeTravel("actualSize", icon: "magnifyingglass", triggers: ["Reset Zoom"]))
        view.addItem(
            item("Zoom In", zoomIn, key: "+", id: "zoomIn").typeTravel("zoomIn", icon: "plus.magnifyingglass"))
        view.addItem(zoomAlternates[0])
        view.addItem(
            item("Zoom Out", zoomOut, key: "-", id: "zoomOut").typeTravel("zoomOut", icon: "minus.magnifyingglass"))
        view.addItem(zoomAlternates[1])
        view.addItem(.separator())
        view.addItem(
            item("Cast", .navigation(.cast), id: "cast")
                .typeTravel("cast", icon: "rectangle.portrait.and.arrow.right.fill"))
        view.addItem(.separator())
        let developer = submenu("Developer", in: view)
        developer.addItem(
            item(
                "View Source", .navigation(.viewSource), key: "u",
                modifiers: [.command, .option], id: "viewSource", priority: .promptAfterConsumedByWebView
            ).typeTravel("viewSource", icon: "curlybraces", triggers: ["View Source"]))
        let toggleDevTools = WindowCommand.developer(.toggleTools)
        developer.addItem(
            item(
                "Developer Tools", toggleDevTools, key: "i", modifiers: [.command, .option], id: "developerTools",
                priority: .promptAfterConsumedByWebView
            ).typeTravel("devTools", icon: "hammer.fill", triggers: ["Developer Tools", "Debug Tools", "Devtools"]))
        let f12 = item(
            "Developer Tools", toggleDevTools, key: "\u{F70F}", modifiers: [], id: "developerTools_Alternate",
            priority: .promptAfterConsumedByWebView)
        f12.isHidden = true
        f12.allowsKeyEquivalentWhenHidden = true
        developer.addItem(f12)
        developer.addItem(
            item(
                "Inspect Elements", .developer(.inspect), key: "c",
                modifiers: [.command, .option], id: "inspectElements", priority: .promptAfterConsumedByWebView
            ).typeTravel("inspectElements", icon: "scope", triggers: ["Inspect Element"]))
        developer.addItem(
            item(
                "JavaScript Console", .developer(.console), key: "j",
                modifiers: [.command, .option], id: "javaScriptConsole"
            ).typeTravel(
                "javaScriptConsole", icon: "terminal",
                triggers: ["Toggle console", "Console", "Javascript Console", "JS console"]))
        developer.addItem(
            item(
                "Network Inspector", .developer(.network), id: "networkInspector"
            ).typeTravel("networkInspector", icon: "wifi", triggers: ["Network Inspector"]))
        developer.addItem(
            item(
                "Toggle Developer Mode", .developer(.toggleDeveloperMode), key: "d",
                modifiers: [.control], id: "toggleDeveloperMode", priority: .promptAfterConsumedByWebView
            ).typeTravel("toggleDeveloperMode", icon: "hammer.fill", triggers: ["Developer Mode"]))
        developer.addItem(.separator())
        developer.addItem(item("Simulate Software Update", #selector(ApplicationDelegate.simulateSoftwareUpdate(_:))))
        developer.addItem(item("Simulate Time Away", #selector(ApplicationDelegate.simulateTimeAway(_:))))
        view.addItem(.separator())
        view.addItem(
            item(
                "Enter/Exit Full Screen", #selector(NSWindow.toggleFullScreen(_:)), key: "f",
                modifiers: [.command, .control], id: "fullscreen", priority: .promptAfterConsumedByWebView
            ).typeTravel(
                "togglefullscreen", icon: "arrow.up.left.and.arrow.down.right",
                triggers: ["Enter Full Screen", "Exit Full Screen", "Full Screen", "Toggle Full Screen"]))
        let exit = item(
            "Exit", .peek(.exit), key: "\u{1B}", modifiers: [], id: "exit",
            priority: .promptAfterConsumedByWebView)
        exit.isHidden = true
        exit.allowsKeyEquivalentWhenHidden = true
        view.addItem(exit)

        let spaces = submenu("Spaces", in: menu)
        spaces.addItem(
            item("New Space…", .spaces(.new), id: "newSpace")
                .typeTravel("newSpace", icon: "plus.rectangle.portrait", triggers: ["Create New Space"]))
        spaces.addItem(
            item("Edit Theme…", .spaces(.editTheme)).typeTravel(
                "editSpaceTheme", icon: "paintbrush.pointed.fill",
                triggers: ["Theme", "Edit Theme", "Edit Space Theme"]))
        spaces.addItem(
            item("Rename Space", .spaces(.rename))
                .typeTravel("renameSpace", icon: "character.cursor.ibeam"))
        spaces.addItem(
            item("Change Profile", .spaces(.changeProfile))
                .typeTravel("changeProfile", icon: "person.fill"))
        spaces.addItem(.separator())
        spaces.addItem(
            item(
                "Next Space", .spaces(.next), key: "\u{F703}",
                modifiers: [.command, .option], id: "focusNextSpace"
            ).typeTravel("nextSpace", icon: "arrow.right.to.line", triggers: ["Focus Next Space"]))
        spaces.addItem(
            item(
                "Previous Space", .spaces(.previous), key: "\u{F702}",
                modifiers: [.command, .option], id: "focusPreviousSpace"
            ).typeTravel("previousSpace", icon: "arrow.left.to.line", triggers: ["Focus Previous Space"]))
        let spaceItems = NSMenuItem.separator()
        spaces.addItem(spaceItems)
        spacesMainMenuProvider = SpacesMainMenuProvider(
            menu: spaces, after: spaceItems, keyBindings: store.keyBindings
        ) { [store] in store.state.spaces.map(\.name) }
        spaces.addItem(.separator())
        spaces.addItem(
            item(
                "Manage Spaces…", .spaces(.toggleManager), id: "openSpaceManager"
            ).typeTravel(
                "openSpaceManager", icon: "rectangle.portrait.on.rectangle.portrait",
                triggers: ["Space Management", "Organize", "Toggle Space Manager", "View Spaces"]))

        let tabs = submenu("Tabs", in: menu)
        tabs.addItem(newTab())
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
                modifiers: .control, id: ModalItemSwitcher.cycleNextTabID, priority: .overrideWebView),
            item(
                "Tab Switcher (backward)", .tabs(.cycleRecent(forward: false)),
                key: "\u{19}", modifiers: [.control, .shift], id: ModalItemSwitcher.cyclePreviousTabID,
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
        for position in 1...MainMenu.lastTabTag {
            let go = item(
                position == MainMenu.lastTabTag ? "Go to last Sidebar Item" : "Go to Sidebar Item \(position)",
                position == MainMenu.lastTabTag ? .tabs(.selectLast) : .tabs(.select(position - 1)), key: "\(position)",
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

        let archive = submenu("Archive", in: menu)
        let back = WindowCommand.navigation(.back)
        let forward = WindowCommand.navigation(.forward)
        let alternates = [
            item("Go Back", back, key: "\u{F702}", id: "goBack_Alternate"),
            item("Go Forward", forward, key: "\u{F703}", id: "goForward_Alternate"),
        ]
        for alternate in alternates {
            alternate.isHidden = true
            alternate.allowsKeyEquivalentWhenHidden = true
        }
        archive.addItem(
            item("Go Back", back, key: "[", id: "goBack", priority: .overrideWebView)
                .typeTravel("back", icon: "arrow.backward", triggers: ["Go Back", "Back", "Navigate Back"]))
        archive.addItem(alternates[0])
        archive.addItem(
            item("Go Forward", forward, key: "]", id: "goForward", priority: .overrideWebView)
                .typeTravel("goForward", icon: "arrow.right", triggers: ["Go Forward", "Forward", "Navigate Forward"]))
        archive.addItem(alternates[1])
        archive.addItem(.separator())
        archive.addItem(
            item("View History", .navigation(.viewHistory), key: "y", id: "viewHistory")
                .typeTravel("history", icon: "book", triggers: ["Show History", "History"]))
        archive.addItem(
            item("View Archive…", .library(.toggleArchive), id: "viewArchive")
                .typeTravel("viewArchive", icon: "archivebox", triggers: ["Archive"]))
        archive.addItem(
            item("Clear Archive", .library(.clearArchive), id: "clearArchive")
                .typeTravel("clearArchive", icon: "archivebox", triggers: ["Clear Archive", "Delete Archive"]))

        submenu("Extensions", in: menu).delegate = extensionsMenu

        let window = submenu("Window", in: menu)
        window.addItem(item("Stay On Top", .chrome(.toggleStayOnTop)))
        window.addItem(
            item(
                "Minimize Window", #selector(NSWindow.performMiniaturize(_:)), key: "m", id: "minimize",
                priority: .overrideWebView
            ).typeTravel("minimize", icon: "arrow.down.right.and.arrow.up.left"))
        window.addItem(item("Zoom", #selector(NSWindow.performZoom(_:))))
        window.addItem(.separator())
        window.addItem(
            item(
                "View Library", .library(.toggle), key: "l",
                modifiers: [.command, .shift], id: "viewLibrary"
            ).typeTravel("openLibrary", icon: "archivebox", triggers: ["Library"]))
        window.addItem(
            item(
                "View Downloads", .library(.toggleDownloads), key: "j",
                modifiers: [.command, .shift], id: "viewDownloads"
            ).typeTravel("openDownloads", icon: "arrow.down.circle", triggers: ["Downloads"]))
        window.addItem(
            item("View Media…", .library(.viewMedia)).typeTravel(
                "viewScreenshotsAndCaptures", icon: "photo.on.rectangle.angled",
                triggers: ["Screenshots", "Captures", "Videos", "Media"]))
        window.addItem(.separator())
        window.addItem(item("Bring All to Front", #selector(NSApplication.arrangeInFront(_:))))
        application.windowsMenu = window

        let help = submenu("Help", in: menu)
        help.addItem(
            item("Restore Data", #selector(ApplicationDelegate.restoreData(_:)))
                .typeTravel("restoreData", icon: "opticaldiscdrive", triggers: ["Restore", "Backup"]))
        help.addItem(.separator())
        let troubleshooting = submenu("Troubleshooting", in: help)
        troubleshooting.addItem(
            item("Open Task Manager", .developer(.taskManager)).typeTravel(
                "openTaskManager", icon: "exclamationmark.triangle",
                triggers: ["Task", "Manager", "Task Manager", "Cpu", "Memory: RAM"]))
        troubleshooting.addItem(.separator())
        troubleshooting.addItem(
            item("Reveal \(appName) Data", .developer(.revealData))
                .typeTravel("revealArcData", icon: "list.clipboard", bump: 0.1))
        troubleshooting.addItem(
            item("Copy \(appName) Info", .developer(.copyInfo))
                .typeTravel("copyArcInfo", icon: "list.clipboard", bump: 0.1))
        application.helpMenu = help

        application.mainMenu = menu
        keyBindingMenuManager = KeyBindingMenuManager(menu: menu, client: store.keyBindings)
    }

    private func submenu(_ title: String, in menu: NSMenu) -> NSMenu {
        let submenu = NSMenu(title: title)
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        menu.addItem(item)
        return submenu
    }

    private func item(
        _ title: String, _ command: WindowCommand, key: String = "", modifiers: NSEvent.ModifierFlags = .command,
        id: String? = nil, priority: KeyBinding.Priority = .low
    ) -> NSMenuItem {
        let item = item(
            title, #selector(BrowserWindowController.performWindowCommand(_:)), key: key, modifiers: modifiers, id: id,
            priority: priority)
        item.windowCommand = command
        return item
    }

    private func item(
        _ title: String, _ action: Selector, key: String = "", modifiers: NSEvent.ModifierFlags = .command,
        id: String? = nil, priority: KeyBinding.Priority = .low
    ) -> NSMenuItem {
        let item =
            id.map { id in
                let item = KeyBindableMenuItem(title: title, action: action, keyEquivalent: key)
                item.arcKeyBindingID = id
                item.arcKeyBindingPriority = priority
                return item
            } ?? NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = key.isEmpty ? [] : modifiers
        return item
    }
}

extension NSWindow {
    @objc func closeWindow(_ sender: Any?) { performClose(sender) }
}
