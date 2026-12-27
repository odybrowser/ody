#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    enum ShellStep: Decodable {
        case wait(milliseconds: Int)
        case settle(milliseconds: Int?)
        case snapshot(label: String)
        case menu(id: String, window: Int?)
        case openWindow(kind: String, url: URL?)
        case closeWindow(window: Int, ask: Bool?)
        case focusWindow(window: Int)
        case reopenClosedWindow
        case dockReopen
        case openLinks(urls: [URL])
        case newTab(window: Int, url: URL)
        case select(window: Int, tab: String)
        case selectSpace(window: Int, space: String)
        case sidebar(window: Int, action: String, tab: String?, folder: String?, to: String?)
        case drop(window: Int, tab: String, onto: String, index: Int?)
        case space(window: Int, action: String, name: String, to: String?)
        case createProfile(name: String)
        case moveToSpace(window: Int, tab: String, space: String)
        case folderChoices(window: Int, folder: String, hiddenLinks: [URL], filters: [String]?)
        case liveFolder(window: Int, action: String, pulls: [GitHubPullRequest]?)
        case transfer(window: Int, tab: String, space: String, favorites: Bool?)
        case tearOff(window: Int, tab: String)
        case deleteProfile(name: String)
        case imports(action: String, file: String?, space: String?, index: Int?, name: String?)
        case engine(name: String, arguments: [String: String]?)
        case answerDialog(window: Int, accept: Bool)
        case capture
        case flush
        case backup(as: String?)
        case restoreBackup(backup: String)
        case armFault(database: String, kind: String, times: Int?)
        case lockDirectory(locked: Bool)
        case scriptQuit(downloads: [Bool]?, failures: [String]?)
        case quit
        case crash
    }
#endif
