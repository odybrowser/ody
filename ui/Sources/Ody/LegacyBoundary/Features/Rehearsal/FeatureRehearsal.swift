#if DEBUG
    import AppKit
    import OdyApplication
    import OdyDomain

    @MainActor
    final class FeatureRehearsal {
        struct Failure: Error, CustomStringConvertible {
            let description: String
            init(_ description: String) { self.description = description }
        }

        struct Outcome {
            var report: FeatureReport?
            var notes: [String: String] = [:]
        }

        private let legacy: SidebarStore

        init(legacy: SidebarStore) {
            self.legacy = legacy
        }

        func perform(_ step: FeatureStep) throws -> Outcome {
            var outcome = Outcome()
            switch step {
            case .features(let label): outcome.report = FeatureReport(label: label, legacy: legacy)
            case .command(let window, let command):
                let commands = try model(window).features.commands
                outcome.notes["enabled"] = "\(commands.state(of: command).isEnabled)"
                commands.perform(command)
                if let switcher = try model(window).features.switcher.switcher {
                    let cards = try model(window).features.switcherCards
                    outcome.notes["switcher"] = switcher.shown.map {
                        ($0 == switcher.focused ? "*" : "") + (cards.card(for: $0)?.title ?? "")
                    }.joined(separator: ", ")
                }
            case .commandStates(let window, let commands):
                let router = try model(window).features.commands
                for command in commands {
                    let state = router.state(of: command)
                    outcome.notes["\(command)"] =
                        state.isHidden == true ? "hidden" : state.isEnabled ? "enabled" : "disabled"
                }
            case .find(let window, let action, let text): try find(action, text, in: try model(window))
            case .typeInBar(let window, let text):
                guard let bar = try model(window).features.commandBar.bar else { throw Failure("no command bar") }
                bar.edit(text, selection: NSRange(location: text.utf16.count, length: 0), deleting: false)
            case .submitBar(let window):
                guard let bar = try model(window).features.commandBar.bar else { throw Failure("no command bar") }
                bar.submit([])
            case .switcher(let window, let action): try switcher(action, in: try model(window))
            case .editTheme(let window, let space, let action, let hue):
                try editTheme(action, hue: hue, of: SpaceID(space), in: try model(window))
            case .themeCoding(let file): outcome.notes = try themeCoding(file)
            case .queryTracker(let events): outcome.notes = queryTracker(events)
            case .peek(let window, let action): try peek(action, in: try model(window))
            case .little(let window, let action, let space):
                try little(action, space: space.map(SpaceID.init), in: try model(window))
            case .littleRules: outcome.notes = littleRules()
            case .profiles(let action, let profile, let value):
                outcome.notes = try profiles(action, profile.map(ProfileID.init), value)
            case .extensions(let window, let action, let id):
                let extensions = try model(window).features.extensions
                try self.extensions(action, id: id, in: extensions)
                outcome.notes["picker"] = extensions.picker?.focusedExtension ?? "none"
            case .menu(let window, let item, let perform, let tools, let collapse):
                outcome.notes = try menu(
                    item, perform: perform == true, tools: tools == true, collapse: collapse == true,
                    in: try model(window))
            case .windowUndo(let window, let redo):
                guard let undo = try model(window).window?.undoManager else { throw Failure("no undo manager") }
                outcome.notes["title"] = redo == true ? undo.redoMenuItemTitle : undo.undoMenuItemTitle
                if redo == true { undo.redo() } else { undo.undo() }
            }
            return outcome
        }

        private func find(_ action: String, _ text: String?, in model: WindowModel) throws {
            let find = model.features.find
            guard let target = model.frontPage.map(PageNavigationTarget.init) else { throw Failure("no page") }
            switch action {
            case "update": find.update(text ?? "", on: target)
            case "dismiss": find.dismiss(on: target)
            default: throw Failure("unknown find action \(action)")
            }
        }

        private func peek(_ action: String, in model: WindowModel) throws {
            let peek = model.features.peek
            if action == "siteSettings" { return model.openAllSiteSettings() }
            guard let page = model.peek else { throw Failure("no Peek in front") }
            switch action {
            case "expand": peek.expand()
            case "close": peek.close(animated: false)
            case "escape", "escapeConsumed":
                peek.escapePressed(
                    consumedKeyDown: action == "escapeConsumed", isEditingText: false, by: PageID(page.id))
            default: throw Failure("unknown Peek action \(action)")
            }
        }

        private func little(_ action: String, space: SpaceID?, in model: WindowModel) throws {
            let little = model.features.little
            switch action {
            case "openInDestination": little.openInDestination()
            case "move":
                guard let space else { throw Failure("no Space to move to") }
                little.move(to: space)
            case "showMoveMenu": little.perform(.showMoveMenu)
            case "tip": little.showTipIfDue()
            case "dismissTip": little.dismissTip()
            case "updateDestination": little.updateDestination()
            default: throw Failure("unknown Little action \(action)")
            }
        }

        private func extensions(_ action: String, id: String?, in extensions: WindowExtensions) throws {
            let actionID = id ?? extensions.actions.first?.id
            switch action {
            case "run":
                guard let actionID else { throw Failure("no extension action") }
                extensions.run(actionID)
            case "togglePin":
                guard let found = extensions.actions.first(where: { $0.id == actionID }) else {
                    throw Failure("no extension action")
                }
                extensions.togglePin(of: found)
            case "closePopup": extensions.closePopup()
            case "openPicker": extensions.openPicker()
            case "pickerNext": extensions.movePickerFocus(by: 1)
            default: throw Failure("unknown extensions action \(action)")
            }
        }

        private func profiles(_ action: String, _ profile: ProfileID?, _ value: String?) throws -> [String: String] {
            guard let engine = legacy.windows.first?.engine else { throw Failure("no window") }
            let controller = legacy.features.profiles
            func named() throws -> ProfileID {
                guard let profile else { throw Failure("the step needs a profile") }
                return profile
            }
            switch action {
            case "facts":
                guard let facts = controller.facts(of: try named()) else { throw Failure("no profiles host") }
                return [
                    "block": facts.block?.rawValue ?? "none", "spaces": "\(facts.spaces)",
                    "importing": "\(facts.isImporting)", "pendingMove": "\(facts.hasPendingMove)",
                ]
            case "delete":
                let block = controller.delete(try named())
                return ["deleted": "\(block == nil)", "block": block?.rawValue ?? "none"]
            case "setSearch":
                let preferences = engine.browserContext(id: try named().rawValue).preferences
                guard
                    let choice = SearchChoices.choice(
                        for: value, among: preferences.searchEngines, keyword: { $0.keyword })
                else { throw Failure("no search engine \(value ?? "")") }
                preferences.setDefaultSearchEngine(choice)
                return [:]
            case "setSuggestions":
                engine.browserContext(id: try named().rawValue).preferences.includesSearchSuggestions = value == "true"
                return [:]
            case "settings":
                var notes: [String: String] = [:]
                for entry in legacy.visibleProfiles(in: engine) {
                    let preferences = engine.browserContext(id: entry.id).preferences
                    let offered = SearchChoices.offered(
                        from: preferences.searchEngines, default: preferences.defaultSearchEngine,
                        isPrepopulated: { $0.isPrepopulated })
                    notes[entry.name] =
                        "search=\(preferences.defaultSearchEngine?.keyword ?? "-") "
                        + "suggestions=\(preferences.includesSearchSuggestions) offered=\(offered.count)"
                }
                return notes
            case "rules":
                var notes: [String: String] = [:]
                for (isDefault, spaces, importing, pending) in [
                    (true, 0, false, false), (false, 1, false, false), (false, 0, true, false),
                    (false, 0, false, true), (false, 0, false, false), (false, 1, true, true),
                ] {
                    let facts = ProfileDeletionFacts(
                        isDefault: isDefault, spaces: spaces, isImporting: importing, hasPendingMove: pending)
                    notes["default=\(isDefault) spaces=\(spaces) importing=\(importing) pendingMove=\(pending)"] =
                        facts.block?.rawValue ?? "none"
                }
                return notes
            default: throw Failure("unknown profiles action \(action)")
            }
        }

        private func littleRules() -> [String: String] {
            let link = URL(string: "https://example.com/a")!
            let shown = LittleShownPage(entryURL: link, pageURL: link, canGoBack: false, wasOpenedByATab: false)
            var navigated = shown
            navigated.canGoBack = true
            let visible = CGRect(x: 0, y: 0, width: 1440, height: 900)
            return [
                "restoresRegularWindow": "\(LittleRestoring.restores(isLittle: false, afterAutomaticUpdate: false))",
                "restoresLittleWindow": "\(LittleRestoring.restores(isLittle: true, afterAutomaticUpdate: false))",
                "restoresLittleAfterUpdate": "\(LittleRestoring.restores(isLittle: true, afterAutomaticUpdate: true))",
                "reusesSameLink": "\(shown.isReused(for: link))",
                "reusesAfterNavigation": "\(navigated.isReused(for: link))",
                "bar": "\(LittleFrames.bar(under: CGPoint(x: 1424, y: 884), visible: visible))",
                "page":
                    "\(LittleFrames.centered(LittleFrames.pageSize(saved: nil), on: CGPoint(x: 100, y: 100), visible: visible))",
                "tipThirdShowing": "\(LittleTip.isDue(for: .mainMenu, isShown: false, count: 2))",
            ]
        }

        private func switcher(_ action: String, in model: WindowModel) throws {
            let switcher = model.features.switcher
            switch action {
            case "next": switcher.focusAdjacent(1)
            case "previous": switcher.focusAdjacent(-1)
            case "commit": switcher.complete(selecting: true)
            case "cancel": switcher.complete(selecting: false)
            case "close": switcher.closeFocused()
            default: throw Failure("unknown switcher action \(action)")
            }
        }

        private func editTheme(_ action: String, hue: Double?, of space: SpaceID, in model: WindowModel) throws {
            let spaces = model.features.spaces
            switch action {
            case "begin": spaces.presentStyleEditor(for: space, from: .sidebar)
            case "pick":
                spaces.updateStyleEditor { editor in
                    editor.didDragColorKnob(
                        to: CGPoint(x: cos((hue ?? 0) * 2 * .pi) * 0.6, y: sin((hue ?? 0) * 2 * .pi) * 0.6))
                    return editor.didEndGesture()
                }
            case "addColor": spaces.updateStyleEditor { $0.didAddColor() }
            case "end": spaces.dismissStyleEditor()
            default: throw Failure("unknown theme action \(action)")
            }
        }

        private func themeCoding(_ file: String) throws -> [String: String] {
            guard let url = CandidateConfiguration.inside(AppEngine.dataDirectory.appendingPathComponent(file)) else {
                throw Failure("\(file) is outside the data directory")
            }
            let data = try Data(contentsOf: url)
            let theme = try JSONDecoder().decode(WindowTheme.self, from: data)
            let written = try JSONSerialization.jsonObject(with: JSONEncoder().encode(theme)) as? NSDictionary
            let read = try JSONSerialization.jsonObject(with: data) as? NSDictionary
            return ["equal": "\(written == read)", "keys": "\(read?.count ?? 0)"]
        }

        private func queryTracker(_ events: [String]) -> [String: String] {
            var tracker = QueryTracker<String>()
            var text = ""
            var answered: CommandBarQuery?
            var notes: [String: String] = [:]
            for (index, event) in events.enumerated() {
                let parts = event.split(separator: ":", maxSplits: 1).map(String.init)
                let query = CommandBarQuery(text: text, keyword: nil)
                var released: String?
                switch parts[0] {
                case "edit":
                    text = parts.count > 1 ? parts[1] : ""
                    tracker.edited()
                case "submit": released = tracker.submit("return", answered: answered, for: query)
                case "arrive":
                    answered = CommandBarQuery(text: parts.count > 1 ? parts[1] : "", keyword: nil)
                    released = tracker.arrived(answered, for: query)
                case "restart": tracker.restart()
                default: break
                }
                notes[String(format: "%02d %@", index, event)] =
                    "released=\(released ?? "-") holds=\(tracker.pending != nil) generation=\(tracker.generation)"
            }
            return notes
        }

        private func model(_ window: UUID) throws -> WindowModel {
            guard let model = legacy.windows.first(where: { $0.id == window }) else {
                throw Failure("no window \(window)")
            }
            return model
        }
    }
#endif
