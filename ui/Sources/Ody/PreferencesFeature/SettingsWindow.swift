import AppKit
import ODK
import OdyApplication
import OdyDomain
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController {
    private let tabs = NSTabViewController()
    private let engine: any BrowserApplication
    private let profiles: ProfilesController
    private let frontProfile: () -> UUID?
    private let state: PreferencesState

    init(
        engine: any BrowserApplication, features: ApplicationFeatures, clients: SettingsClients,
        openSettings: @escaping (ChromiumSettings, UUID) -> Void, openHelp: @escaping (URL) -> Void,
        createProfile: @escaping () -> Void, frontProfile: @escaping () -> UUID?
    ) {
        self.engine = engine
        profiles = features.profiles
        self.frontProfile = frontProfile
        state = PreferencesState(profiles: clients.profiles)
        super.init(window: nil)
        tabs.tabStyle = .toolbar
        add("General", symbol: "gearshape") {
            GeneralPreferencePane(
                adBlocker: clients.adBlocker, previews: features.accounts.preferences,
                softwareUpdate: features.updates
            ) { [weak tabs] in
                tabs?.selectedTabViewItemIndex = 1
            }
        }
        add("Profiles", symbol: "person") {
            ProfilePreferencePane(
                engine: engine, spaces: clients.spaces, state: state, openSettings: openSettings, openHelp: openHelp,
                create: createProfile, delete: { [weak self] in self?.delete($0) },
                rename: { [weak self] in self?.rename($0) },
                askAboutArchive: { [weak self] in self?.askAboutArchive($0, for: $1) })
        }
        add("Links", symbol: "macwindow.on.rectangle") {
            LinksPreferencePane(
                peekLinks: features.peekLinks, keyBindings: clients.keyBindings, linkRouting: clients.linkRouting,
                spaces: clients.spaces, preferences: state)
        }
        add("Shortcuts", symbol: "keyboard") {
            ShortcutsPane(keyBindings: clients.keyBindings, state: state) {
                openSettings(.extensionShortcuts, frontProfile() ?? SidebarProfile.defaultID)
            }
        }
        add("Advanced", symbol: "slider.horizontal.3") {
            AdvancedPreferencePane(setRestoresLastSession: engine.setRestoresLastSession) {
                openSettings(.settings, frontProfile() ?? SidebarProfile.defaultID)
            }
        }
        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.center()
        self.window = window
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func showWindow(_ sender: Any?) {
        if window?.isVisible != true {
            tabs.selectedTabViewItemIndex = 0
            state.selectedKeyBindableActionIdentifier = nil
            state.currentProfileID = SidebarProfile.defaultID
            state.reload()
        }
        super.showWindow(sender)
    }

    func showShortcuts(selecting identifier: String) {
        showWindow(nil)
        tabs.selectedTabViewItemIndex = SettingsPane.shortcuts.rawValue
        state.selectedKeyBindableActionIdentifier = identifier
    }

    func showPane(_ pane: SettingsPane, showAirTrafficControl: Bool = false) {
        showWindow(nil)
        tabs.selectedTabViewItemIndex = pane.rawValue
        if showAirTrafficControl { state.showsAirTrafficControl = true }
    }

    static func bringForwardIfOpen() {
        NSApplication.shared.windows.first { $0.windowController is SettingsWindowController && $0.isVisible }?
            .makeKeyAndOrderFront(nil)
    }

    func profileCreated(_ id: UUID) {
        state.reload()
        state.currentProfileID = id
    }

    private func delete(_ profile: ProfileState) {
        guard let window else { return }
        DialogSheet.present(on: window) { dismiss in
            DeleteProfileDialog(profileName: profile.name) { [profiles, state] in
                let block = profiles.delete(ProfileID(profile.id))
                if let block, block.keepsTheQuestionOpen { return block.explanation }
                dismiss()
                guard block == nil else { return nil }
                state.reload()
                state.currentProfileID = profiles.shownAfterDeletion?.rawValue ?? SidebarProfile.defaultID
                return nil
            } cancel: {
                dismiss()
            }
        }
    }

    private func askAboutArchive(_ threshold: AutoArchiveInactiveThreshold, for profileID: UUID) {
        guard let window else { return }
        let profiles = state.profiles.map(\.id)
        DialogSheet.present(on: window) { [engine] dismiss in
            AutoArchiveProfilesDialog(
                threshold: threshold, profileName: engine.userVisibleName(of: profileID) ?? ""
            ) { all in
                if all { AutoArchiveThresholds.setForAll(threshold, profiles: profiles) }
                dismiss()
            }
        }
    }

    private func rename(_ profile: ProfileState) {
        guard let window else { return }
        let others = Set(state.profiles.filter { $0.id != profile.id }.map(\.name))
        DialogSheet.present(on: window) { dismiss in
            NameChangeDialog(name: profile.name, unallowedNames: others) { [engine, state] name in
                engine.browserContext(id: profile.id).setUserVisibleName(name)
                state.reload()
                dismiss()
            } onCancel: {
                dismiss()
            }
        }
    }

    private func add(_ title: String, symbol: String, @ViewBuilder pane: () -> some View) {
        let controller = NSHostingController(rootView: pane())
        controller.preferredContentSize = NSSize(width: 684, height: 562)
        controller.title = title
        let item = NSTabViewItem(viewController: controller)
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        tabs.addTabViewItem(item)
    }
}

struct SettingsClients {
    let profiles: any ProfileQueries
    let spaces: any SpaceRecords
    let keyBindings: KeyBindingsClient
    let adBlocker: AdBlocker
    let linkRouting: LinkRoutingClient
}

struct ProfileState: Identifiable, Equatable {
    let id: UUID
    let name: String
}

@MainActor
@Observable
final class PreferencesState {
    var currentProfileID = SidebarProfile.defaultID
    var selectedKeyBindableActionIdentifier: String?
    var showsAirTrafficControl = false
    private(set) var profiles: [ProfileState] = []
    @ObservationIgnored private let queries: any ProfileQueries

    init(profiles: any ProfileQueries) {
        queries = profiles
    }

    var currentProfile: ProfileState? { profiles.first { $0.id == currentProfileID } ?? profiles.first }

    func reload() {
        profiles = queries.profiles.map { ProfileState(id: $0.id.rawValue, name: $0.name) }
    }
}
