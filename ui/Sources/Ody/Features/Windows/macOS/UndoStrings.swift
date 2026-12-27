enum UndoStrings {
    static let archiveTab = "Archive Tab"
    static let archiveTabs = "Archive Tabs"
    static let closePeek = "Close Peek"
    static let deleteFolder = "Delete Folder"
    static let deleteSpace = "Delete Space"
    static let moveItem = "Move Item"
    static let moveItems = "Move Items"
    static let turnIntoFolder = "Turn into Folder"
    static let updateTheme = "Update Theme"
    static func clearTabs(_ count: Int) -> String { count == 1 ? "Clear Tab" : "Clear Tabs" }
}
