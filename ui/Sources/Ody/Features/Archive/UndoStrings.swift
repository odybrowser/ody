package enum UndoStrings {
    package static let archiveTab = "Archive Tab"
    package static let archiveTabs = "Archive Tabs"
    package static let closePeek = "Close Peek"
    package static let deleteFolder = "Delete Folder"
    package static let deleteSpace = "Delete Space"
    package static let moveItem = "Move Item"
    package static let moveItems = "Move Items"
    package static let turnIntoFolder = "Turn into Folder"
    package static let updateTheme = "Update Theme"
    package static func clearTabs(_ count: Int) -> String { count == 1 ? "Clear Tab" : "Clear Tabs" }
}
