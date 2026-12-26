import OdyApplication

package enum WindowCommand: Hashable, Sendable, Codable {
    case navigation(NavigationCommand)
    case find(FindCommand)
    case commandBar(CommandBarCommand)
    case tabs(TabCommand)
    case panes(PaneCommand)
    case outline(OutlineCommand)
    case spaces(SpaceCommand)
    case library(LibraryCommand)
    case peek(PeekCommand)
    case capture(CaptureCommand)
    case developer(DeveloperCommand)
    case extensions(ExtensionCommand)
    case little(LittleCommand)
    case chrome(WindowChromeCommand)
}
