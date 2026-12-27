import AppKit
import OdyApplication
import OdyProfiles
import SwiftUI

struct SpaceManagementCardHeader: View {
    let features: WindowFeatures
    let space: SpaceEntry
    @Binding var isPickingIcon: Bool
    @Binding var isEditingName: Bool
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false
    @State private var isIconHovered = false
    @State private var isProfileHovered = false
    @State private var isProfileMenuOpen = false
    @FocusState private var isIconFocused: Bool

    private var isDark: Bool { colorScheme == .dark }
    private var hoverInk: Color { isDark ? .white : .black }
    private var hoveredText: Color {
        isDark ? .white.opacity(0.8) : Color(.sRGB, red: 14 / 255, green: 15 / 255, blue: 16 / 255, opacity: 0.9)
    }

    var body: some View {
        let highlighted = isHovered || isPickingIcon || isEditingName || isIconFocused
        let showsIcon = space.icon != nil || highlighted
        let row = RoundedRectangle(cornerRadius: 12, style: .circular)
        let rowFill =
            isDark
            ? Color(.sRGB, red: 0.980, green: 0.984, blue: 1, opacity: 0.10)
            : Color(.sRGB, red: 0.055, green: 0.059, blue: 0.063, opacity: 0.05)
        HStack(spacing: 5) {
            name
                .padding(.leading, showsIcon ? 30.5 : 0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: showsIcon)
                .overlay(alignment: .leading) { iconButton(highlighted: highlighted) }
            profileMenu
                .padding(.trailing, 5.5)
            themeButton
        }
        .padding(.horizontal, 6)
        .frame(height: 34)
        .padding(.bottom, 2)
        .background(highlighted ? rowFill : .clear, in: row)
        .contentShape(row)
        .onPagedHover { isHovered = $0 }
    }

    private var themeButton: some View {
        Button {
            features.spaces.presentStyleEditor(for: space.id, from: .library)
        } label: {
            Image(systemName: "paintbrush.pointed.fill")
                .font(.system(size: 12.5, weight: .regular))
                .offset(x: -0.5)
                .foregroundStyle(hoverInk.opacity(0.3))
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .odyToolTip("Edit Space theme")
        .accessibilityLabel("Edit Space theme")
    }

    private func iconButton(highlighted: Bool) -> some View {
        let well = RoundedRectangle(cornerRadius: 4, style: .circular)
        return Button {
            isPickingIcon = true
        } label: {
            ZStack {
                well.fill(hoverInk.opacity(isIconHovered ? 0.1 : 0))
                if let icon = space.icon {
                    SpaceIconGlyph(icon: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.maxContrast)
                }
                well.strokeBorder(hoverInk.opacity(highlighted ? 0.3 : 0), style: StrokeStyle(dash: [4, 2]))
            }
            .frame(width: 24, height: 24)
            .contentShape(well)
        }
        .buttonStyle(.plain)
        .focused($isIconFocused)
        .onPagedHover { isIconHovered = $0 }
        .odyToolTip("Edit Space icon")
        .accessibilityLabel("Edit Space icon")
        .popover(isPresented: $isPickingIcon, arrowEdge: .bottom) {
            SpaceIconPicker(selection: space.icon) { icon in
                features.spaces.setIcon(icon, for: space.id)
                isPickingIcon = false
            }
        }
    }

    @ViewBuilder private var name: some View {
        if isEditingName {
            SpaceNameField(name: space.name) { value in
                isEditingName = false
                guard let name = value?.trimmingCharacters(in: .whitespacesAndNewlines),
                    !name.isEmpty, features.spaces.space(space.id)?.name != name
                else { return }
                features.spaces.rename(space.id, to: name)
            }
            .frame(height: 22)
            .frame(maxWidth: .infinity)
        } else {
            Button {
                isEditingName = true
            } label: {
                Text(space.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(hoverInk.opacity(0.45))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .odyToolTip("Rename Space")
        }
    }

    private var profileMenu: some View {
        let profile = features.profiles.name(of: space.profile)
        return Menu {
            SpaceProfileMenuItems(commands: features.commands, profiles: features.profiles, space: space)
        } label: {
            HStack(spacing: 3.75) {
                Image(systemName: "person.crop.circle")
                    .foregroundStyle(Color(white: isDark ? 0.93 : 0.09))
                    .frame(width: 14, height: 14)
                Text(profile)
                    .lineLimit(1)
                    .frame(maxWidth: 96)
                    .foregroundStyle(isProfileHovered ? hoveredText : hoverInk.opacity(0.3))
            }
            .font(.system(size: 11, weight: .medium))
            .padding(.vertical, 4)
            .padding(.horizontal, 6)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Profile: \(profile)")
        }
        .menuStyle(.button)
        .buttonStyle(SpaceProfileChipStyle(isHovered: isProfileHovered, isMenuOpen: isProfileMenuOpen))
        .menuIndicator(.hidden)
        .fixedSize()
        .onPagedHover { isProfileHovered = $0 }
        .onReceive(NotificationCenter.default.publisher(for: NSMenu.didBeginTrackingNotification)) { _ in
            if isProfileHovered, features.spacePages.window?.isKeyWindow == true { isProfileMenuOpen = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSMenu.didEndTrackingNotification)) { _ in
            isProfileMenuOpen = false
        }
        .animation(
            reduceMotion ? nil : .interpolatingSpring(mass: 0.25, stiffness: 75, damping: 35, initialVelocity: 30),
            value: isProfileHovered
        )
        .odyToolTip("Change Profile")
    }
}

private struct SpaceProfileChipStyle: ButtonStyle {
    let isHovered: Bool
    let isMenuOpen: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule(style: .continuous)
        let fill = Color(white: colorScheme == .dark ? 0.11 : 0.973)
        let isPressed = configuration.isPressed || isMenuOpen
        let opacity = isPressed ? 0.8 : isHovered ? 1.0 : 0.3
        configuration.label
            .background {
                shape.fill(fill.opacity(opacity))
                    .shadow(color: .black.opacity(isHovered ? 0.1 : 0), radius: 8)
            }
            .contentShape(shape)
            .animation(
                reduceMotion ? nil : .interpolatingSpring(mass: 0.25, stiffness: 75, damping: 25, initialVelocity: 20),
                value: isPressed
            )
    }
}

private struct SpaceNameField: NSViewRepresentable {
    let name: String
    let finish: (String?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(finish: finish) }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField(string: name)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 13, weight: .semibold)
        field.cell?.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setAccessibilityLabel("Space name")
        field.delegate = context.coordinator
        DispatchQueue.main.async { [weak field] in field?.selectText(nil) }
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {}

    static func dismantleNSView(_ field: NSTextField, coordinator: Coordinator) {
        field.delegate = nil
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        private var finish: ((String?) -> Void)?

        init(finish: @escaping (String?) -> Void) { self.finish = finish }

        func controlTextDidEndEditing(_ notification: Notification) {
            complete((notification.object as? NSTextField)?.stringValue)
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard selector == #selector(NSResponder.cancelOperation(_:)) else { return false }
            complete(nil)
            control.abortEditing()
            return true
        }

        private func complete(_ name: String?) {
            guard let finish else { return }
            self.finish = nil
            finish(name)
        }
    }
}

struct SpaceProfileMenuItems: View {
    let commands: WindowCommands
    let profiles: any ProfileQueries
    let space: SpaceEntry

    var body: some View {
        ForEach(profiles.profiles.sorted { $0.name < $1.name }) { profile in
            Toggle(
                profile.name,
                isOn: Binding {
                    profile.id == space.profile
                } set: { _ in
                    commands.perform(.spaces(.setProfile(profile.id, of: space.id)))
                })
        }
        Divider()
        Button("New Profile…") { commands.perform(.spaces(.newProfileFor(space.id))) }
    }
}
