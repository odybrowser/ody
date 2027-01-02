import AppKit
import ODK
import OdyApplication
import OdyCapture
import OdyDomain

@MainActor
protocol CaptureHost: AnyObject {
    var window: NSWindow? { get }
    var frontPage: (any Page)? { get }
    var theme: WindowTheme { get }
    var topBarColors: TopBarColorClient { get }
    var downloadFolder: URL? { get }
    func select(_ tab: UUID)
    func show(_ notice: CaptureNotice, on page: UUID)
    func dismissNotice()
}

@MainActor
final class CaptureController: CommandHandling {
    let library: CaptureLibrary
    let region = RegionCapture()
    let portrait = PortraitCaptureController()
    let tools = CaptureToolMemory()
    let projectEditor = WindowPreviewPanel()
    weak var host: (any CaptureHost)?
    var pasteboard = NSPasteboard.general
    var fullPage: (file: URL, page: UUID, unwritten: Data?)?

    init(library: CaptureLibrary) { self.library = library }

    var holdsResult: Bool { region.hasResult }

    func state(of command: CaptureCommand) -> CommandState { .enabled(host?.frontPage != nil) }

    func perform(_ command: CaptureCommand) {
        if let page = host?.frontPage { perform(command, on: page) }
    }

    func perform(_ command: CaptureCommand, on page: any Page) {
        switch command {
        case .region: startRegion(on: page)
        case .fullPage: captureFullPage(of: page)
        case .portrait: portrait.capture(page: page, in: self, quick: false)
        }
    }

    func startRegion(on page: any Page) {
        portrait.cancel()
        region.begin(on: page, in: self)
    }

    func windowResignedKey() { region.windowResignedKey() }

    func cancel() {
        portrait.cancel()
        region.cancel()
        projectEditor.close()
    }

    func copy(_ png: Data?, for page: UUID) {
        host?.show(png.map(write) ?? false ? .copied : .copyFailed, on: page)
    }

    func write(_ png: Data) -> Bool {
        pasteboard.clearContents()
        return pasteboard.setData(png, forType: .png)
    }
}
