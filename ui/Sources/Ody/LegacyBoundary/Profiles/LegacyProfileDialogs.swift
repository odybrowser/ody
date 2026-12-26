import AppKit
import OdyApplication
import OdyDomain
import SwiftUI

@MainActor
enum ProfileDialogUtils {
    static func createProfile(checking spaceIDs: [UUID] = [], in model: WindowModel) {
        guard let window = model.window else { return }
        let spaces = model.state.spaces.map { CreateProfileDialogSpaceInfo(id: $0.id, title: $0.name, theme: $0.theme) }
        DialogSheet.present(on: window) { dismiss in
            CreateProfileDialog(
                existingProfileNames: Set(model.profiles.map(\.name)), spaces: spaces, checked: Set(spaceIDs)
            ) { [weak model] name, spaceIDs in
                dismiss()
                Task {
                    guard let model, let profileID = await model.createProfile(named: name) else { return }
                    if !confirmSwitch(spaceIDs, to: profileID, in: model) {
                        SettingsWindowController.bringForwardIfOpen()
                    }
                }
            } cancel: {
                dismiss()
                SettingsWindowController.bringForwardIfOpen()
            }
        }
    }

    static func createProfileForSpaceCreation(in model: WindowModel) {
        guard let window = model.window else { return }
        DialogSheet.present(on: window) { dismiss in
            CreateProfileDialog(
                behavior: .createOnly, existingProfileNames: Set(model.profiles.map(\.name)), spaces: [], checked: []
            ) { [weak model] name, _ in
                dismiss()
                Task {
                    guard let model, let profileID = await model.createProfile(named: name) else { return }
                    model.features.spaces.updateCreation { $0.profile = ProfileID(profileID) }
                }
            } cancel: {
                dismiss()
            }
        }
    }

    static func changeProfile(of space: SidebarSpace, in model: WindowModel) {
        guard let window = model.window else { return }
        DialogSheet.present(on: window) { dismiss in
            ChangeProfileDialog(
                focusedSpaceName: space.name, profiles: model.profiles, selectedProfile: space.profileID
            ) { [weak model] profileID in
                dismiss()
                guard let model else { return }
                if let profileID {
                    confirmSwitch([space.id], to: profileID, in: model)
                } else {
                    createProfile(checking: [space.id], in: model)
                }
            } onDismiss: {
                dismiss()
            }
        }
    }

    @discardableResult
    static func confirmSwitch(_ spaceIDs: [UUID], to profileID: UUID, in model: WindowModel) -> Bool {
        let spaceIDs = spaceIDs.filter { model.state.space($0).map { $0.profileID != profileID } ?? false }
        guard let window = model.window, !spaceIDs.isEmpty else { return false }
        guard spaceIDs.contains(where: { !model.state.tabs(in: $0).isEmpty }) else {
            model.setProfile(profileID, forSpaces: spaceIDs)
            return false
        }
        let spaces = spaceIDs.compactMap { model.state.space($0)?.name }
        DialogSheet.present(on: window) { dismiss in
            SwitchProfileDialog(profile: model.profileName(profileID), spaces: spaces) { [weak model] proceed in
                dismiss()
                if proceed { model?.setProfile(profileID, forSpaces: spaceIDs) }
            }
        }
        return true
    }
}

extension ProfileDialogUtils {
    static func confirmMove(tabCount: Int, to name: String, in model: WindowModel, proceed: @escaping () -> Void) {
        ProfilePrompts.confirmMove(tabCount: tabCount, to: name, on: model.window, proceed: proceed)
    }

    static func confirmLittleSwitch(to profileID: UUID, in model: WindowModel) {
        ProfilePrompts.confirmLittleSwitch(to: model.profileName(profileID), on: model.window) { [weak model] in
            model?.setLittleProfile(profileID)
        }
    }
}
