import AppKit
import ODK
import OdyApplication

@MainActor
final class LegacyDeveloperHost: DeveloperHost {
    weak var model: WindowModel?
    private let engine: any BrowserApplication

    init(engine: any BrowserApplication) {
        self.engine = engine
    }

    var frontTools: (any PageTools)? { (model?.frontPage?.devTools).map(DevToolsTarget.init) }
    var developerModeAddress: URL? { model?.developerModeURL }
    var isDeveloperModeOn: Bool { model.map { $0.developerMode.isEnabled(for: $0.developerModeURL) } ?? false }
    var hasTaskManager: Bool { engine.supportsTaskManager }

    func toggleDeveloperMode() {
        if let model { model.developerMode.toggle(for: model.developerModeURL) }
    }

    func showTaskManager() { engine.showTaskManager() }
    func revealData() { NSWorkspace.shared.activateFileViewerSelecting([AppEngine.dataDirectory]) }
    func copyInfo() { model?.copyInfo(profileCount: engine.allProfiles().count) }
}
