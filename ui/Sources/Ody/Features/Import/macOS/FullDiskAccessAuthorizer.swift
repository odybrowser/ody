import AppKit

enum FullDiskAccessAuthorizer {
    static var isAuthorized: Bool {
        let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        let files =
            ["Safari/CloudTabs.db", "Safari/Bookmarks.plist", "Application Support/com.apple.TCC/TCC.db"]
            .map { library.appendingPathComponent($0).path } + ["/Library/Preferences/com.apple.TimeMachine.plist"]
        guard let file = files.first(where: FileManager.default.fileExists(atPath:)) else { return false }
        return NSData(contentsOfFile: file) != nil
    }

    static func openSystemSettings() {
        NSWorkspace.shared.open(
            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
    }
}
