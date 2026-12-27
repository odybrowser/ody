import AppKit
import OdyApplication
import SwiftUI

@MainActor
enum ProfilePrompts {
    static let bypassMoveKey = "shouldBypassConfirmInterProfileMoveDialog"

    static func confirmMove(tabCount: Int, to name: String, on window: NSWindow?, proceed: @escaping () -> Void) {
        guard !UserDefaults.standard.bool(forKey: bypassMoveKey) else { return proceed() }
        guard let window else { return }
        DialogSheet.present(on: window) { dismiss in
            MoveTabsDialog(space: name, plural: tabCount != 1) { move, dontAsk in
                dismiss()
                guard move else { return }
                if dontAsk { UserDefaults.standard.set(true, forKey: bypassMoveKey) }
                proceed()
            }
        }
    }

    static func confirmLittleSwitch(to name: String, on window: NSWindow?, proceed: @escaping () -> Void) {
        let key = LittleBrowserPreferences.bypassProfileDialogKey
        guard !UserDefaults.standard.bool(forKey: key) else { return proceed() }
        guard let window else { return }
        DialogSheet.present(on: window) { dismiss in
            SwitchLittleProfileDialog(profile: name) { accepted, dontAsk in
                dismiss()
                guard accepted else { return }
                if dontAsk { UserDefaults.standard.set(true, forKey: key) }
                proceed()
            }
        }
    }
}

private struct SwitchLittleProfileDialog: View {
    let profile: String
    let done: (_ proceed: Bool, _ dontAsk: Bool) -> Void
    @State private var dontAsk = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DialogIcon(systemName: "person.crop.circle.badge.questionmark")
            (Text("Switch to your ") + Text(profile).fontWeight(.heavy) + Text(" Profile?"))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(DialogColor.title)
                .padding(.top, 17)
            Text("Each Profile has different browser data, so this webpage might look a little different.")
                .font(.system(size: 14))
                .foregroundStyle(DialogColor.body)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
                .padding(.trailing, 5)
            HStack(spacing: 8) {
                Toggle("Don’t ask again", isOn: $dontAsk)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 14))
                    .foregroundStyle(DialogColor.body)
                Spacer()
                DialogButtonView(title: "Cancel", kind: .cancel) { done(false, false) }.fixedSize()
                DialogButtonView(title: "Switch it up", kind: .primary) { done(true, dontAsk) }.fixedSize()
            }
            .padding(.top, 30)
            .padding(.trailing, -10)
        }
        .padding(.horizontal, 38)
        .padding(.top, 38)
        .padding(.bottom, 27)
        .frame(width: 455)
    }
}

private struct MoveTabsDialog: View {
    let space: String
    let plural: Bool
    let done: (_ move: Bool, _ dontAsk: Bool) -> Void
    @State private var dontAsk = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DialogIcon(systemName: "arrow.left.arrow.right.circle")
            (Text(plural ? "Move tabs to " : "Move tab to ") + Text(space).fontWeight(.heavy) + Text("?"))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(DialogColor.title)
                .padding(.top, 17)
            (Text(space).fontWeight(.bold)
                + Text(
                    """
                     is using a different Profile, so you might get logged out or lose your progress in \
                    \(plural ? "these tabs" : "this tab").

                    This can’t be undone!
                    """))
                .font(.system(size: 14))
                .foregroundStyle(DialogColor.body)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
                .padding(.trailing, 5)
            HStack(spacing: 8) {
                Toggle("Don’t ask again", isOn: $dontAsk)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 14))
                    .foregroundStyle(DialogColor.body)
                Spacer()
                DialogButtonView(title: "Cancel", kind: .cancel) { done(false, false) }
                DialogButtonView(title: "Move it", kind: .primary) { done(true, dontAsk) }
            }
            .padding(.top, 30)
            .padding(.trailing, -10)
        }
        .padding(.horizontal, 38)
        .padding(.top, 38)
        .padding(.bottom, 27)
        .frame(width: 455)
    }
}

struct SwitchProfileDialog: View {
    let profile: String
    let spaces: [String]
    let done: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DialogIcon(systemName: "person.crop.circle.badge.questionmark")
            (Text("Switch to your ") + Text(profile).fontWeight(.heavy) + Text(" Profile?"))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(DialogColor.title)
                .padding(.top, 17)
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(DialogColor.body)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
                .padding(.trailing, 5)
            HStack(spacing: 8) {
                Spacer()
                DialogButtonView(title: "Cancel", kind: .cancel) { done(false) }
                DialogButtonView(title: spaces.count == 1 ? "Switch it up" : "Switch them up", kind: .primary) {
                    done(true)
                }
            }
            .padding(.top, 43)
            .padding(.trailing, -10)
        }
        .padding(.horizontal, 38)
        .padding(.top, 38)
        .padding(.bottom, 27)
        .frame(width: 455)
    }

    private var message: AttributedString {
        var names = AttributedString(spaces.joined(separator: ", "))
        names.font = .system(size: 14, weight: .bold)
        return "Each Profile has different browser data, so your " + names
            + AttributedString(
                """
                 \(spaces.count == 1 ? "Space" : "Spaces") might look a little different!

                For example, you might get logged out of some websites, see different Favorites up top, or need to \
                re-install an extension.

                This action cannot be undone.
                """)
    }
}
