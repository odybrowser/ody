#if DEBUG
    import Foundation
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

        init(model: CandidateModel, legacy: SidebarStore) {
            self.model = model
            self.legacy = legacy
        }

        func perform(_ step: ServiceStep) async throws -> Outcome {
            switch step {
            case .imports(let action, let file, let window, let profile, let index, let name):
                return try await imports(action, file: file, window: window, profile: profile, index: index, name: name)
            }
        }

        func file(_ path: String?) throws -> URL {
            guard let path else { throw Failure("the step needs a file") }
            return AppEngine.dataDirectory.appendingPathComponent(path)
        }
    }
#endif
