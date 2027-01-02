import AppKit
import OdyApplication
import OdyDomain
import OdyProfiles
import SwiftUI

struct SpaceCreationView: View {
    private static let artworkTop: CGFloat = 36
    private static let artworkHeight: CGFloat = 40

    let spaces: SpaceEditorController
    let profiles: any ProfileQueries
    let creation: SpaceCreation
    let newProfile: () -> Void
    let focusesName: Bool
    @State private var hasFocusedName = false
    @State private var pickingIcon = false
    @State private var choosingTheme = false
    @State private var lifted = false
    @State private var glowing = false
    @State private var cardFaded = false
    @FocusState private var nameFocused: Bool
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let editing = creation.phase == .editing
        GeometryReader { geometry in
            VStack(spacing: 0) {
                let rest = Self.artworkTop + Self.artworkHeight / 2
                SpaceCreationArtwork(flip: lifted ? 1 : 0, glowing: glowing)
                    .frame(height: Self.artworkHeight)
                    .scaleEffect(lifted ? 2 : 1)
                    .offset(y: lifted ? geometry.size.height / 2 + 12 - rest : 0)
                    .opacity(cardFaded ? 0 : 1)
                    .zIndex(1)
                    .padding(.top, Self.artworkTop)
                form
                    .opacity(editing ? 1 : 0)
                    .animation(.easeInOut(duration: 0.25).delay(0.05), value: editing)
            }
        }
        .padding(.horizontal, 14)
        .allowsHitTesting(editing)
        .onChange(of: focusesName, initial: true) {
            guard focusesName, !hasFocusedName else { return }
            (hasFocusedName, nameFocused) = (true, true)
        }
        .onChange(of: nameFocused) { hasFocusedName = true }
        .task(id: editing) {
            guard !editing else { return }
            let clicked = ContinuousClock.now
            withAnimation(.spring(response: 0.8, dampingFraction: 1).delay(0.3)) { lifted = true }
            try? await Task.sleep(until: clicked + .milliseconds(1330))
            glowing = true
            try? await Task.sleep(until: clicked + .milliseconds(1775))
            withAnimation(.easeInOut(duration: 0.4)) { cardFaded = true }
            try? await Task.sleep(until: clicked + .milliseconds(2180))
            spaces.completeCreation()
        }
    }

    private var form: some View {
        VStack(spacing: 0) {
            Text("Create a Space")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(theme.foreground)
                .padding(.top, 18)
            Text("Separate your tabs for life, work, projects, and more.")
                .font(.system(size: 13))
                .lineSpacing(1.5)
                .foregroundStyle(theme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.top, 11)
            VStack(spacing: 8) {
                card(fill: colorScheme == .dark ? .white.opacity(0.08) : .white.opacity(0.55)) {
                    Button {
                        pickingIcon = true
                    } label: {
                        icon {
                            if let glyph = creation.icon {
                                SpaceIconGlyph(icon: glyph)
                            } else {
                                Image(systemName: "plus.square.dashed")
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .popover(isPresented: $pickingIcon, arrowEdge: .bottom) {
                        SpaceIconPicker(selection: creation.icon) { icon in
                            spaces.updateCreation { $0.icon = icon }
                            pickingIcon = false
                        }
                    }
                    TextField("Space name…", text: title)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(theme.foreground)
                        .focused($nameFocused)
                        .onSubmit {
                            spaces.triggerCreation(
                                reducingMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
                        }
                        .background(ClickAwayMonitor(isActive: nameFocused) { nameFocused = false })
                }
                card {
                    icon { Image(systemName: "face.smiling") }
                    Text("Profile")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.foreground)
                        .fixedSize()
                    profilePicker.layoutPriority(1)
                    Spacer(minLength: 0)
                    Image(systemName: "info.circle")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.foreground.opacity(0.8))
                        .odyToolTip(
                            "You can use a Profile to give this Space its own logins, history, and browsing data.")
                }
                Button {
                    choosingTheme = true
                } label: {
                    card {
                        icon { Image(systemName: "paintbrush.pointed.fill") }
                        Text("Choose a Theme")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(theme.foreground)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .background(
                    SpaceStyleEditorAnchor(isPresented: choosingTheme, onClose: { choosingTheme = false }) {
                        SpaceCreationStyleEditorView(spaces: spaces)
                    })
            }
            .padding(.top, 31)
            Spacer(minLength: 16)
            Button {
                spaces.triggerCreation(reducingMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
            } label: {
                Text("Create Space")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(creation.canCreate ? 1 : 0.35))
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(
                        createColor.opacity(creation.canCreate ? 1 : 0.4),
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!creation.canCreate)
            Button("Cancel") { spaces.cancelCreation() }
                .buttonStyle(.plain)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.foreground.opacity(0.6))
                .padding(.top, 14)
                .padding(.bottom, 16)
        }
    }

    private var createColor: Color {
        (spaces.creationTheme ?? .default).primaryColorPalette.shadedDark.color
    }

    private var title: Binding<String> {
        Binding {
            creation.title
        } set: { title in
            spaces.updateCreation { $0.title = title }
        }
    }

    private var profilePicker: some View {
        Menu {
            ForEach(profiles.profiles) { profile in
                Toggle(
                    profile.name,
                    isOn: Binding {
                        profile.id == creation.profile
                    } set: { _ in
                        spaces.updateCreation { $0.profile = profile.id }
                    })
            }
            Divider()
            Button("New Profile…", action: newProfile)
        } label: {
            HStack(spacing: 4) {
                Text(profiles.name(of: creation.profile)).lineLimit(1).truncationMode(.tail)
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(theme.foreground)
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background(theme.foreground.opacity(0.09), in: Capsule())
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func icon(@ViewBuilder _ image: () -> some View) -> some View {
        image()
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(theme.foreground.opacity(0.6))
            .frame(width: 20)
    }

    private func card(fill: Color? = nil, @ViewBuilder content: () -> some View) -> some View {
        let dark = colorScheme == .dark
        return HStack(spacing: 8) { content() }
            .padding(.leading, 8)
            .padding(.trailing, 10)
            .frame(height: 36)
            .background(
                fill ?? (dark ? .white.opacity(0.11) : .black.opacity(0.045)),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .shadow(color: .black.opacity(dark ? 0 : 0.08), radius: 0.5, y: 0.5)
    }
}
