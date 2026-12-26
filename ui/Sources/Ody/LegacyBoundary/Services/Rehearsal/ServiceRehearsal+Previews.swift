#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    extension ServiceRehearsal {
        func previews(_ action: String, window: UUID, tab: UUID?, url: URL?) async throws -> Outcome {
            guard let model = legacy.windows.first(where: { $0.id == window }) else { throw Failure("no window") }
            let previews = model.features.previews
            var outcome = Outcome()
            func named() throws -> UUID {
                guard let tab else { throw Failure("the step needs a tab") }
                return tab
            }
            switch action {
            case "kind":
                let tab = try named()
                outcome.notes["kind"] =
                    previews.calendarPreview(for: tab) != nil
                    ? "calendar"
                    : previews.outlookCalendar(for: tab) != nil
                        ? "outlookCalendar"
                        : previews.gmailInbox(for: tab) != nil
                            ? "gmail"
                            : previews.outlookInbox(for: tab) != nil
                                ? "outlookMail"
                                : previews.recentPagesSite(for: tab).map { "recent \($0.rawValue)" } ?? "none"
            case "refreshGmail":
                guard let inbox = previews.gmailInbox(for: try named()) else { throw Failure("no Gmail preview") }
                gmail = inbox
                gmailProfile = model.shownProfileID
                let tab = try named()
                Task { await previews.refreshGmail(inbox, from: tab) }
            case "gmail":
                guard let gmail, let gmailProfile else { throw Failure("no Gmail inbox remembered") }
                outcome.notes = [
                    "state": Self.text(gmail.state),
                    "registered":
                        "\(previews.accounts.knownGmailInbox(for: gmail.account, profile: gmailProfile) === gmail)",
                    "shown": "\(tab.flatMap { previews.gmailInbox(for: $0) } === gmail)",
                ]
                if let tab, let shown = previews.gmailInbox(for: tab) {
                    outcome.notes["shownState"] = Self.text(shown.state)
                }
            case "signInOutlook":
                guard let inbox = previews.outlookInbox(for: try named()) else { throw Failure("no Outlook preview") }
                outlook = inbox
                previews.signInToOutlook(from: try named(), target: inbox)
                if let created = previews.accounts.outlookSignIns.tab(of: ObjectIdentifier(inbox)) {
                    outcome.bound["$signIn"] = created.rawValue.uuidString
                }
                outcome.notes["state"] = Self.text(inbox.state)
            case "callback":
                let handled = previews.signInPageSettled(try named(), at: url)
                await Task.yield()
                try? await Task.sleep(for: .milliseconds(300))
                outcome.notes["handled"] = "\(handled)"
                if let outlook { outcome.notes["state"] = Self.text(outlook.state) }
            case "connectCalendar":
                guard let schedule = previews.calendarPreview(for: try named())?.schedule else {
                    throw Failure("no calendar preview")
                }
                calendar = schedule
                previews.connectCalendar(from: try named())
                try? await Task.sleep(for: .milliseconds(600))
                outcome.notes = [
                    "connecting": "\(schedule.connecting)", "signIns": "\(previews.calendarSignIns.count)",
                ]
                if let created = previews.calendarSignIns.keys.first {
                    outcome.bound["$calendarSignIn"] = created.uuidString
                }
            case "cancelCalendar":
                calendar?.cancelConnection()
                try? await Task.sleep(for: .milliseconds(400))
            case "calendar":
                guard let calendar else { throw Failure("no calendar remembered") }
                outcome.notes = [
                    "connecting": "\(calendar.connecting)", "accounts": "\(calendar.accounts.count)",
                    "message": calendar.message ?? "none", "signIns": "\(previews.calendarSignIns.count)",
                ]
            case "counts": outcome.notes = previews.accounts.counts.mapValues(String.init)
            default: throw Failure("unknown previews action \(action)")
            }
            return outcome
        }

        private static func text<Item>(_ state: PreviewLoadState<Item>) -> String {
            switch state {
            case .loading: "loading"
            case .unavailable: "unavailable"
            case .loaded(let items): "loaded \(items.count)"
            case .signedOut(let error): "signedOut" + (error.map { " (\($0))" } ?? "")
            }
        }

        func liveFolders(_ action: String, window: UUID, folder: UUID?) async throws -> Outcome {
            guard let model = legacy.windows.first(where: { $0.id == window }) else { throw Failure("no window") }
            var outcome = Outcome()
            switch action {
            case "create":
                guard model.state.gitHubFolders(in: model.selectedSpaceID).isEmpty else {
                    throw Failure("the Space already has a Live Folder")
                }
                model.toggleGitHubFolder(in: model.selectedSpaceID)
                guard let created = model.state.gitHubFolders(in: model.selectedSpaceID).first else {
                    throw Failure("no Live Folder was made")
                }
                outcome.bound["$liveFolder"] = created.id.uuidString
            case "refresh":
                guard let folder else { throw Failure("the step needs a folder") }
                model.refreshLiveFolder(folder, manual: true)
            case "delete":
                guard let folder else { throw Failure("the step needs a folder") }
                model.deleteFolder(folder)
            case "state": break
            default: throw Failure("unknown liveFolders action \(action)")
            }
            let refreshes = legacy.features.liveFolders
            outcome.notes["jobs"] = "\(refreshes.running.count)"
            if let folder {
                outcome.notes["jobProfile"] =
                    refreshes.running[folder].flatMap { legacy.features.imports.engine.userVisibleName(of: $0) }
                    ?? "none"
                let record = model.state.tree.folder(folder)
                outcome.notes["exists"] = "\(record != nil)"
                outcome.notes["profile"] =
                    record?.gitHub.flatMap { legacy.features.imports.engine.userVisibleName(of: $0.profileID) }
                    ?? "none"
                outcome.notes["rows"] = model.state.tree.tabs(under: folder).map(\.title).joined(separator: " | ")
                outcome.notes["fetched"] = "\(record?.gitHub?.lastFetch != nil)"
                outcome.notes["error"] = record?.gitHub?.error.map { "\($0)" } ?? "none"
            }
            return outcome
        }
    }
#endif
