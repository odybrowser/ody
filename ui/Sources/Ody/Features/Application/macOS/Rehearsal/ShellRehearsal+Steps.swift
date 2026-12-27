#if DEBUG
    import AppKit
    import ODK
    import OdyApplication
    import OdyDomain

    extension ShellRehearsal {
        func perform(_ step: ShellStep) async throws -> [String: String] {
            switch step {
            case .wait(let milliseconds): try await Task.sleep(for: .milliseconds(milliseconds))
            case .settle(let milliseconds): try await settle(within: milliseconds ?? 3000)
            case .snapshot(let label): snapshots.append(ShellReport.snapshot(label, of: delegate))
            case .menu(let id, let window): return try menu(id, in: try window.map(scope)?.window)
            case .openWindow(let kind, let url): try openWindow(kind, url: url)
            case .closeWindow(let window, let ask):
                let window = try scope(window).window
                if ask == true { window?.performClose(nil) } else { window?.close() }
            case .focusWindow(let window): try scope(window).window?.makeKeyAndOrderFront(nil)
            case .reopenClosedWindow:
                guard windows.reopenClosed() != nil else { throw Failure("no closed window") }
            case .dockReopen:
                _ = delegate.applicationShouldHandleReopen(NSApplication.shared, hasVisibleWindows: false)
            case .openLinks(let urls): delegate.application(NSApplication.shared, open: urls)
            case .newTab(let window, let url): try scope(window).opening.newTab(url)
            case .select(let window, let tab):
                let scope = try scope(window)
                scope.sidebar.perform(.select(try content(tab, in: scope)))
            case .selectSpace(let window, let name): try scope(window).switching.selectSpace(try space(name))
            case .sidebar(let window, let action, let tab, let folder, let to):
                try sidebar(action, tab: tab, folder: folder, to: to, in: try scope(window))
            case .drop(let window, let tab, let onto, let index):
                return try drop(tab, onto: onto, index: index ?? 0, in: try scope(window))
            case .space(let window, let action, let name, let to):
                try space(action, name: name, to: to, in: try scope(window))
            case .createProfile(let name):
                guard let profile = await app.createProfile(named: name) else { throw Failure("no profile") }
                return ["profile": "\(profile.rawValue)"]
            case .moveToSpace(let window, let tab, let name):
                let scope = try scope(window)
                guard let item = scope.records.item(of: try content(tab, in: scope)) else { throw Failure("no row") }
                scope.sidebar.perform(.moveItems([item], to: try space(name)))
            case .folderChoices(let window, let name, let hiddenLinks, let filters):
                let scope = try scope(window)
                let folder = try folder(name, in: scope)
                guard let store = scope.records.store(holding: ItemID.folder(folder)) else { throw Failure("no store") }
                let choices = ManagedFolderChoices(hiddenLinks: Set(hiddenLinks), filters: filters.map(Set.init))
                try store.commit(.setFolderChoices(folder, to: choices))
            case .engine(let name, let arguments):
                guard let control = AppEngine.engineControl else { throw Failure("this engine has no controls") }
                let arguments = try resolved(arguments ?? [:])
                guard let state = control(name, arguments) else { throw Failure("refused") }
                return name == "state" ? state : arguments.filter { $0.key == "sessions" }
            case .answerDialog(let window, let accept):
                guard let dialog = try scope(window).features.shownDialog else { throw Failure("no dialog") }
                app.features.requests.answer(dialog, accepting: accept)
            default: return try await features(step)
            }
            return [:]
        }

        private func openWindow(_ kind: String, url: URL?) throws {
            switch kind {
            case "regular": delegate.newWindow(nil)
            case "standalone": delegate.blankWindow(nil)
            case "incognito": delegate.newIncognitoWindow(nil)
            case "little": windows.openLittle(url.map { .externalLink($0) } ?? .mainMenu, profile: nil)
            default: throw Failure("no window kind \(kind)")
            }
            if kind != "little", let url { app.windows.all.last?.opening.newTab(url) }
        }

        private func sidebar(_ action: String, tab: String?, folder: String?, to: String?, in scope: WindowScope) throws
        {
            let content = try tab.map { try content($0, in: scope) }
            let folder = try folder.map { try self.folder($0, in: scope) }
            let command: SidebarCommand? =
                switch (action, content, folder) {
                case ("close", let content?, _): .close(content)
                case ("archivePinned", let content?, _): .archivePinned(content)
                case ("rename", let content?, _): .renameTab(content, to: to ?? "")
                case ("mute", let content?, _): .toggleMute(content)
                case ("separate", let content?, _): .separate(content)
                case ("wrap", let content?, _): scope.records.item(of: content).map { .wrapInFolder([$0]) }
                case ("toggleFolder", _, let folder?): .toggleFolder(folder)
                case ("renameFolder", _, let folder?): .renameFolder(folder, to: to ?? "")
                case ("deleteFolder", _, let folder?): .deleteFolders([folder])
                case ("folderToSpace", _, let folder?): .turnFolderIntoSpace(folder)
                case ("undo", _, _): .undo
                case ("redo", _, _): .redo
                default: nil
                }
            guard let command else { throw Failure("no sidebar action \(action)") }
            scope.sidebar.perform(command)
        }

        private func drop(_ tab: String, onto: String, index: Int, in scope: WindowScope) throws -> [String: String] {
            let content = try content(tab, in: scope)
            guard let item = scope.records.item(of: content), let root = scope.records.root(of: item) else {
                throw Failure("no row")
            }
            let shown = scope.selection.shownSpace
            let origin: SidebarGrab.Origin =
                switch root {
                case .favorites: .favorites
                case .pinned: .pinned
                case .ordinary: .ordinary
                }
            let placement: DropPlacement =
                switch onto {
                case "favorites": .favorites(shown, index: index)
                case "pinned": .list(.pinned(shown), index: index)
                case "ordinary": .list(.ordinary(shown), index: index)
                default:
                    if let folder = try? folder(onto, in: scope) {
                        .into(folder)
                    } else {
                        .join(try scope.records.item(of: try self.content(onto, in: scope)).unwrap(), last: true)
                    }
                }
            let grab = SidebarGrab(lead: item, origin: origin)
            return ["accepted": "\(scope.sidebar.drop(grab, at: placement))"]
        }

        private func space(_ action: String, name: String, to: String?, in scope: WindowScope) throws {
            let editor = scope.features.spaces
            switch action {
            case "new":
                editor.beginCreation(after: scope.selection.shownSpace)
                editor.updateCreation { $0.title = name }
                editor.completeCreation()
            case "delete": scope.spaces.delete(try space(name))
            case "toFolder":
                scope.features.commands.perform(.spaces(.export(try space(name), into: try space(to ?? ""))))
            case "rename": scope.app.settingsClients.spaces.rename(try space(name), to: to ?? "")
            default: throw Failure("no Space action \(action)")
            }
        }
    }

    extension Optional {
        fileprivate func unwrap() throws -> Wrapped {
            guard let self else { throw ShellRehearsal.Failure("missing value") }
            return self
        }
    }
#endif
