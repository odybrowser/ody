import AppKit
import ODK
import OdyApplication
import OdyDomain

@MainActor
final class WindowScope {
    let records: WindowRecords
    let selection: WindowSelection
    let state: WindowState
    let pages: WindowPages
    let switching: TabSwitching
    weak var window: NSWindow?
    var bringToFront: () -> Void = {}

    init(
        records: WindowRecords, selection: WindowSelection, state: WindowState, pages: WindowPages,
        switching: TabSwitching
    ) {
        self.records = records
        self.selection = selection
        self.state = state
        self.pages = pages
        self.switching = switching
    }

    var id: WindowID { records.window }
    var kind: WindowKind { records.kind }
}
