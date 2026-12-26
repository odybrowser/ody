#if DEBUG
    import AppKit
    import OdyApplication
    import OdyDomain

    struct FeatureReport: Encodable {
        struct Destination: Encodable {
            let page: UUID
            let isPeek: Bool
            let address: String?
            let canGoBack: Bool
            let canGoForward: Bool
            let zoomPercent: Int
        }

        struct Find: Encodable {
            let text: String
            let matches: Int?
            let active: Int?
            let focusesField: Bool
        }

        struct Bar: Encodable {
            let destination: String
            let text: String
            let answered: Bool
            let selected: Int
            let rows: [String]
        }

        struct Switcher: Encodable {
            let shown: [String]
            let focused: Int?
        }

        struct Spaces: Encodable {
            let isCreating: Bool
            let styledSpace: SpaceID?
            let shownTheme: String?
        }

        struct Peek: Encodable {
            let source: String
            let awaitsConfirmation: Bool
        }

        struct Little: Encodable {
            let entryPoint: String
            let isPresented: Bool
            let profile: UUID
            let destination: String?
            let showsMoveMenu: Bool
            let showsTip: Bool
            let tabs: Int
            let frontPageIsInItsWindow: Bool?
        }

        struct Extensions: Encodable {
            let actions: [String]
            let pinned: [String]
            let hasPopup: Bool
            let pickerFocus: String?
        }

        struct Tools: Encodable {
            let display: String?
            let undockedWindows: Int
        }

        struct Undo: Encodable {
            let canUndo: Bool
            let canRedo: Bool
            let undoTitle: String
        }

        struct Window: Encodable {
            let window: UUID
            var isPrivate = false
            var destination: Destination?
            var waitingNavigations = 0
            var find: Find?
            var bar: Bar?
            var switcher: Switcher?
            var spaces: Spaces?
            var undo: Undo?
            var peek: Peek?
            var little: Little?
            var extensions: Extensions?
            var tools: Tools?
            var archiveRecords = 0
            var selectedProfile: UUID?
            var toast: String?
        }

        let label: String
        var windows: [Window] = []
    }

    extension FeatureReport {
        @MainActor
        init(label: String, legacy: SidebarStore) {
            self.label = label
            let privacy = RuntimePrivacy(legacy)
            windows = legacy.windows.map { model in
                var window = Window(window: model.id)
                window.waitingNavigations = model.features.navigation.waiting.count
                guard !privacy.hides(window: model.id) else {
                    window.isPrivate = true
                    return window
                }
                if let page = model.frontPage {
                    let target = PageNavigationTarget(page)
                    window.destination = Destination(
                        page: page.id, isPeek: model.peek?.id == page.id, address: page.url?.absoluteString,
                        canGoBack: model.features.navigation.canGoBack(target), canGoForward: page.canGoForward,
                        zoomPercent: ZoomState(factor: page.zoomFactor).percent)
                    window.find = model.features.find.session(on: target).map {
                        Find(
                            text: $0.text, matches: $0.matches?.count, active: $0.matches?.active,
                            focusesField: $0.focusesField)
                    }
                }
                window.bar = model.features.commandBar.bar.map { bar in
                    Bar(
                        destination: "\(bar.destination)", text: bar.text, answered: bar.answersText,
                        selected: bar.selectedIndex, rows: bar.rows.map { "\($0.id) | \($0.title)" })
                }
                window.switcher = model.features.switcher.switcher.map { switcher in
                    Switcher(
                        shown: switcher.shown.map { model.features.switcherCards.card(for: $0)?.title ?? "" },
                        focused: switcher.shown.firstIndex(of: switcher.focused))
                }
                let spaces = model.features.spaces
                window.spaces = Spaces(
                    isCreating: spaces.creation != nil, styledSpace: spaces.styling?.space,
                    shownTheme: model.space.flatMap { spaces.customTheme(of: SpaceID($0.id)) }.map(Self.summary))
                if let undo = model.window?.undoManager {
                    window.undo = Undo(
                        canUndo: undo.canUndo, canRedo: undo.canRedo, undoTitle: undo.undoMenuItemTitle)
                }
                window.peek = model.features.peek.host?.front.map { front in
                    let source =
                        switch front.source {
                        case .content: "content"
                        case .archived: "archived"
                        }
                    return Peek(source: source, awaitsConfirmation: model.features.peek.isAwaitingConfirmation)
                }
                window.little = model.little.map { state in
                    let little = model.features.little
                    return Little(
                        entryPoint: "\(state.session.entryPoint)", isPresented: state.isPresented,
                        profile: state.profile, destination: little.destinationName,
                        showsMoveMenu: little.showsMoveMenu, showsTip: little.showsTip,
                        tabs: model.state.tabs(in: model.selectedSpaceID).count,
                        frontPageIsInItsWindow: model.frontPage.map { $0.view.window === model.window })
                }
                let extensions = model.features.extensions
                window.extensions = Extensions(
                    actions: extensions.actions.map(\.name), pinned: extensions.pinnedActions.map(\.name),
                    hasPopup: extensions.popup != nil, pickerFocus: extensions.picker?.focusedExtension)
                window.tools = Tools(
                    display: (model.frontPage?.devTools.display).map { "\($0)" },
                    undockedWindows: DevToolsWindowController.openPages.count)
                window.archiveRecords = model.state.archive.count
                window.selectedProfile = model.profileID
                window.toast = model.features.toasts.toast.map { "\($0.message)" }
                return window
            }
        }

        static func summary(_ theme: WindowTheme) -> String {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            return (try? encoder.encode(theme)).map { String(decoding: $0, as: UTF8.self) } ?? ""
        }
    }
#endif
