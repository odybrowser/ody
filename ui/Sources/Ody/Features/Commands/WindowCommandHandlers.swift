import OdyCapture

@MainActor
package struct WindowCommandHandlers {
    package var navigation: any CommandHandling<NavigationCommand>
    package var find: any CommandHandling<FindCommand>
    package var commandBar: any CommandHandling<CommandBarCommand>
    package var tabs: any CommandHandling<TabCommand>
    package var panes: any CommandHandling<PaneCommand>
    package var outline: any CommandHandling<OutlineCommand>
    package var spaces: any CommandHandling<SpaceCommand>
    package var library: any CommandHandling<LibraryCommand>
    package var peek: any CommandHandling<PeekCommand>
    package var capture: any CommandHandling<CaptureCommand>
    package var developer: any CommandHandling<DeveloperCommand>
    package var extensions: any CommandHandling<ExtensionCommand>
    package var little: any CommandHandling<LittleCommand>
    package var chrome: any CommandHandling<WindowChromeCommand>

    package init(
        navigation: any CommandHandling<NavigationCommand>,
        find: any CommandHandling<FindCommand>,
        commandBar: any CommandHandling<CommandBarCommand>,
        tabs: any CommandHandling<TabCommand>,
        panes: any CommandHandling<PaneCommand>,
        outline: any CommandHandling<OutlineCommand>,
        spaces: any CommandHandling<SpaceCommand>,
        library: any CommandHandling<LibraryCommand>,
        peek: any CommandHandling<PeekCommand>,
        capture: any CommandHandling<CaptureCommand>,
        developer: any CommandHandling<DeveloperCommand>,
        extensions: any CommandHandling<ExtensionCommand>,
        little: any CommandHandling<LittleCommand>,
        chrome: any CommandHandling<WindowChromeCommand>
    ) {
        self.navigation = navigation
        self.find = find
        self.commandBar = commandBar
        self.tabs = tabs
        self.panes = panes
        self.outline = outline
        self.spaces = spaces
        self.library = library
        self.peek = peek
        self.capture = capture
        self.developer = developer
        self.extensions = extensions
        self.little = little
        self.chrome = chrome
    }
}
