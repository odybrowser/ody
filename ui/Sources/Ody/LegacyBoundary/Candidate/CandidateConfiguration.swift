import Foundation

enum CandidateConfiguration {
    static var isRequested: Bool {
        guard AppEngine.environment("MODEL") == "candidate", let path = AppEngine.environment("DATA_DIRECTORY")
        else { return false }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL.path
        return !directory.hasPrefix(support.standardizedFileURL.path)
    }

    static var rehearsalScript: URL? {
        AppEngine.environment("MODEL_REHEARSAL").map { URL(fileURLWithPath: $0) }
    }
}
