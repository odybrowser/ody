import AppKit
import ODK
import OdyApplication
import OdyIdentity

@MainActor
final class StoreExtensionsHost: ExtensionsHost {
    weak var scope: WindowScope?
    private let engine: any BrowserApplication

    init(engine: any BrowserApplication) {
        self.engine = engine
    }

    var shownProfile: ProfileID? { scope?.profile }
    var heldProfiles: [ProfileID] { scope?.pages.browsers.keys.map(\.profile) ?? [] }
    var canShowPicker: Bool { scope?.features.siteSettings.isAvailable ?? false }

    func browser(of profile: ProfileID) -> (any Browser)? {
        scope?.pages.browsers.first { $0.key.profile == profile }?.value
    }

    func installed(in profile: ProfileID) -> [BrowserExtension] {
        engine.browserContext(id: profile.rawValue).extensions.items
    }

    func open(_ url: URL) { scope?.opening.newTab(url) }

    func installFormatter(forDeveloperModeOn content: ContentID) {
        guard let scope, scope.kind != .incognito, let profile = scope.records.profile(of: content) else { return }
        engine.browserContext(id: profile.rawValue).extensions.installJSONFormatterIfNeeded()
    }
}

@MainActor
final class StoreDeveloperHost: DeveloperHost {
    weak var scope: WindowScope?
    private let engine: any BrowserApplication

    init(engine: any BrowserApplication) {
        self.engine = engine
    }

    var frontTools: (any PageTools)? { (scope?.front.page?.devTools).map(DevToolsTarget.init) }
    var developerModeAddress: URL? { scope?.front.developerAddress }

    var isDeveloperModeOn: Bool {
        scope.map { $0.app.developerMode.isEnabled(for: $0.front.developerAddress) } ?? false
    }

    var hasTaskManager: Bool { engine.supportsTaskManager }

    func toggleDeveloperMode() {
        if let scope { scope.app.developerMode.toggle(for: scope.front.developerAddress) }
    }

    func showTaskManager() { engine.showTaskManager() }

    func revealData() { NSWorkspace.shared.activateFileViewerSelecting([AppEnvironment.dataDirectory]) }

    func copyInfo() {
        guard let scope else { return }
        let bundle = Bundle.main.infoDictionary ?? [:]
        var model = [CChar](repeating: 0, count: 64)
        var size = model.count
        sysctlbyname("hw.model", &model, &size, nil, 0)
        let info: [String: Any] = [
            "odyVersion":
                "\(bundle["CFBundleShortVersionString"] as? String ?? "") (\(bundle["CFBundleVersion"] as? String ?? ""))",
            "deviceInfo": [
                "deviceId": String(decoding: model.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self),
                "osVersion": "MacOS \(ProcessInfo.processInfo.operatingSystemVersionString)",
            ],
            "extensions": scope.features.extensions.installed.map { ["name": $0.name, "version": $0.version] },
            "numProfiles": engine.allProfiles().count,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: info, options: [.prettyPrinted, .sortedKeys])
        else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(String(decoding: data, as: UTF8.self), forType: .string)
        scope.features.toasts.present(.copiedInfo, at: scope.front.page.map { .windowContent($0.id) } ?? .window)
    }
}
