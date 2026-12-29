import AppKit
import Carbon.HIToolbox
import ODK
import OdyApplication
import OdyIdentity
import OdyProfiles
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController {
    private let tabs = SettingsTabs()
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
                adBlocker: clients.adBlocker, keptSites: clients.keptSites, state: state,
                previews: features.accounts.preferences,
                softwareUpdate: features.updates, openHelp: openHelp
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
                openSettings(.extensionShortcuts, frontProfile() ?? BrowserProfile.initialID)
            }
        }
        add("Advanced", symbol: "slider.horizontal.3") {
            AdvancedPreferencePane(setRestoresLastSession: engine.setRestoresLastSession) {
                openSettings(.settings, frontProfile() ?? BrowserProfile.initialID)
            }
        }
        let window = SettingsWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.center()
        self.window = window
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func showWindow(_ sender: Any?) {
        let opening = window?.isVisible != true
        if opening {
            tabs.selectedTabViewItemIndex = SettingsPane.general.rawValue
            state.selectedKeyBindableActionIdentifier = nil
            state.currentProfileID = BrowserProfile.initialID
            state.reload()
        }
        super.showWindow(sender)
        if opening { window?.makeFirstResponder(nil) }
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
                state.currentProfileID = profiles.shownAfterDeletion?.rawValue ?? BrowserProfile.initialID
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

private final class SettingsWindow: NSWindow {
    private var generalFieldEditor: NSTextView? {
        guard
            (contentViewController as? SettingsTabs)?.selectedTabViewItemIndex == SettingsPane.general.rawValue,
            let editor = firstResponder as? NSTextView, editor.isFieldEditor
        else { return nil }
        return editor
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == kVK_Escape,
            event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty,
            let editor = generalFieldEditor, !editor.hasMarkedText()
        {
            makeFirstResponder(nil)
            return
        }
        if event.type == .leftMouseDown, let field = generalFieldEditor?.delegate as? NSTextField,
            !field.bounds.intersection(field.visibleRect).contains(field.convert(event.locationInWindow, from: nil))
        {
            makeFirstResponder(nil)
        }
        super.sendEvent(event)
    }
}

private final class SettingsTabs: NSTabViewController {
    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        if selectedTabViewItemIndex == SettingsPane.general.rawValue {
            tabView.window?.makeFirstResponder(nil)
        }
    }
}
