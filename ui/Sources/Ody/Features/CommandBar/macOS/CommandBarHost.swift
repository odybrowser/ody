import AppKit
import ODK
import OdyIdentity

struct CommandBarSelection: Equatable {
    var space: SpaceID
    var content: ContentID?
}

struct CommandBarOpening {
    let destination: CommandBar.Destination
    let context: any BrowserContext
    let currentURL: URL?
    let usesPicks: Bool
}

struct CommandBarSurroundings {
    let favicon: (ContentID) -> NSImage?
    let currentFavicon: () -> NSImage?
    let isUnderDialog: () -> Bool
}

@MainActor
protocol CommandBarHost: AnyObject {
    var selection: CommandBarSelection { get }
    var shownContext: (any BrowserContext)? { get }
    func opening(_ destination: CommandBar.Destination) -> CommandBarOpening?
    func commands() -> [CommandAction]
    func perform(
        _ action: CommandBar.Action, in destination: CommandBar.Destination, anchored: Bool, ending end: () -> Void)
    func commandBarEnded()
    func closeWindowHeldForBar()
}
