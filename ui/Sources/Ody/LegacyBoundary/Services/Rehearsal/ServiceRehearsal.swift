#if DEBUG
    import AppKit
    import OdyApplication
    import OdyDomain

    @MainActor
    final class ServiceRehearsal {
        struct Failure: Error, CustomStringConvertible {
            let description: String
            init(_ description: String) { self.description = description }
        }

        struct Outcome {
            var notes: [String: String] = [:]
            var bound: [String: String] = [:]
        }

        let model: CandidateModel
        let legacy: SidebarStore
        var plan = BrowserImport()
        var arcResult: ArcImportResult?
        var sourceResult: SourceImport.Result?
        var gmail: GmailInbox?
        var gmailProfile: UUID?
        var outlook: OutlookInbox?
        var calendar: GoogleCalendarSchedule?
        let pasteboard = NSPasteboard.withUniqueName()

        init(model: CandidateModel, legacy: SidebarStore) {
            self.model = model
            self.legacy = legacy
        }

        func perform(_ step: ServiceStep) async throws -> Outcome {
            switch step {
            case .imports(let action, let file, let window, let profile, let index, let name):
                return try await imports(action, file: file, window: window, profile: profile, index: index, name: name)
            case .previews(let window, let action, let tab, let url):
                return try await previews(action, window: window, tab: tab, url: url)
            case .liveFolders(let window, let action, let folder):
                return try await liveFolders(action, window: window, folder: folder)
            case .media(let window, let action, let page, let value):
                return try media(action, window: window, page: page, value: value)
            case .capture(let window, let action, let value):
                return try capture(action, window: window, value: value)
            case .updates(let action, let value): return try await updates(action, value: value)
            }
        }

        func file(_ path: String?) throws -> URL {
            guard let path else { throw Failure("the step needs a file") }
            return AppEngine.dataDirectory.appendingPathComponent(path)
        }
    }
#endif
