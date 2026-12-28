import Foundation
import ODK
import Observation
import OdyApplication
import OdyIdentity

@MainActor
protocol ExtensionsHost: AnyObject {
    var shownProfile: ProfileID? { get }
    var heldProfiles: [ProfileID] { get }
    var canShowPicker: Bool { get }
    func browser(of profile: ProfileID) -> (any Browser)?
    func installed(in profile: ProfileID) -> [BrowserExtension]
    func open(_ url: URL)
    func installFormatter(forDeveloperModeOn content: ContentID)
}

@MainActor
@Observable
final class WindowExtensions: CommandHandling {
    var picker: ExtensionPicker?
    @ObservationIgnored weak var host: (any ExtensionsHost)?

    private var browser: (any Browser)? { host?.shownProfile.flatMap { host?.browser(of: $0) } }
    private var browsers: [any Browser] { host?.heldProfiles.compactMap { host?.browser(of: $0) } ?? [] }

    var installed: [BrowserExtension] { host?.shownProfile.flatMap { host?.installed(in: $0) } ?? [] }
    var actions: [ExtensionAction] { browser?.extensionActions ?? [] }
    var pinnedActions: [ExtensionAction] { pinnedActions(for: host?.shownProfile) }
    var popup: ExtensionPopup? { browsers.lazy.compactMap(\.extensionPopup).first }

    func pinnedActions(for profile: ProfileID?) -> [ExtensionAction] {
        guard let profile, let actions = host?.browser(of: profile)?.extensionActions else { return [] }
        return actions.filter { $0.pinnedPosition != nil }.sorted { $0.pinnedPosition! < $1.pinnedPosition! }
    }

    func run(_ id: ExtensionAction.ID) { browser?.runExtensionAction(id) }

    func developerModeEntered(on content: ContentID) { host?.installFormatter(forDeveloperModeOn: content) }

    func togglePin(of action: ExtensionAction) {
        browser?.setExtensionPinned(action.pinnedPosition == nil, id: action.id)
    }

    func showMenu(for id: ExtensionAction.ID) { browser?.showExtensionMenu(for: id) }

    func closePopup() {
        for browser in browsers { browser.closeExtensionPopup() }
    }

    func shownProfileChanged() {
        picker = nil
        guard let host else { return }
        for profile in host.heldProfiles where profile != host.shownProfile {
            host.browser(of: profile)?.closeExtensionPopup()
        }
    }

    func openPicker() {
        guard host?.canShowPicker == true else { return }
        picker = ExtensionPicker(focusedExtension: actions.first?.id)
    }

    func movePickerFocus(by step: Int) {
        picker?.moveFocus(by: step, among: actions.map(\.id))
    }

    func state(of command: ExtensionCommand) -> CommandState {
        guard let host else { return .disabled }
        switch command {
        case .add, .manage: return .enabled
        case .openPicker: return .enabled(host.canShowPicker)
        case .run(let id): return .enabled(actions.contains { $0.id == id })
        }
    }

    func perform(_ command: ExtensionCommand) {
        switch command {
        case .add: host?.open(ExtensionPages.store)
        case .manage: host?.open(ExtensionPages.manage)
        case .openPicker: openPicker()
        case .run(let id): run(id)
        }
    }
}
