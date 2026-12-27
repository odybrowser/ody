import ODK
import SwiftUI

struct ProfileList<Footer: View>: View {
    let profiles: [ProfileState]
    let spaceCount: (UUID) -> Int
    @Binding var selection: UUID
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(spacing: 0) {
            Text("Your Profiles")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                .padding(.leading, 16)
            Divider()
            VStack(spacing: 0) {
                ForEach(profiles) { profile in
                    if profile.id != profiles.first?.id { Divider() }
                    row(profile)
                }
            }
            .padding(10)
            Spacer(minLength: 0)
            Divider()
            footer
        }
        .background(PreferencesPaneSectionBackground(fill: PaneColor.list))
    }

    private func row(_ profile: ProfileState) -> some View {
        Button {
            selection = profile.id
        } label: {
            HStack(spacing: 8) {
                Text(profile.name).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 0)
                Text(usage(spaceCount(profile.id))).font(.system(size: 11)).foregroundStyle(.secondary).fixedSize()
            }
            .padding(.horizontal, 12)
            .frame(height: 31)
            .background(profile.id == selection ? PaneColor.selection : .clear, in: RoundedRectangle(cornerRadius: 6))
            .frame(height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(profile.id == selection ? .isSelected : [])
    }

    private func usage(_ spaces: Int) -> String {
        switch spaces {
        case 0: "Not used"
        case 1: "1 Space"
        default: "\(spaces) Spaces"
        }
    }
}

struct EditProfilesFooterView: View {
    let selectedProfile: UUID?
    let inUse: Bool
    let add: () -> Void
    let delete: () -> Void
    let edit: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: add) { Image(systemName: "plus").padding(8).contentShape(Rectangle()) }
            Divider().padding(.vertical, 4)
            Button(action: delete) { Image(systemName: "minus").padding(8).contentShape(Rectangle()) }
                .disabled(inUse || selectedProfile == BrowserProfile.initialID)
                .accessibilityHint(
                    selectedProfile == BrowserProfile.initialID
                        ? "The Default Profile cannot be deleted."
                        : inUse ? "Only Profiles not assigned to any Spaces can be deleted." : "")
            Divider().padding(.vertical, 4)
            Button(action: edit) {
                Image(systemName: "rectangle.and.pencil.and.ellipsis").offset(y: -2).padding(8).contentShape(
                    Rectangle())
            }
            Spacer(minLength: 0)
        }
        .buttonStyle(GlyphStyle())
        .frame(height: 32)
    }

    private struct GlyphStyle: ButtonStyle {
        @Environment(\.isEnabled) private var isEnabled

        func makeBody(configuration: Configuration) -> some View {
            configuration.label.foregroundStyle(
                !isEnabled
                    ? PaneColor.glyphDisabled : configuration.isPressed ? PaneColor.glyphPressed : PaneColor.glyph)
        }
    }
}
