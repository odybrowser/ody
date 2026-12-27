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

    init(records: WindowRecords, selection: WindowSelection, state: WindowState, pages: WindowPages) {
        self.records = records
        self.selection = selection
        self.state = state
        self.pages = pages
    }

    var id: WindowID { records.window }
    var kind: WindowKind { records.kind }
}
