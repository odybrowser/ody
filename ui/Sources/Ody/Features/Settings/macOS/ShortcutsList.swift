import AppKit
import SwiftUI

struct ShortcutsList: View {
    let keyBindings: KeyBindingsClient
    @Bindable var state: PreferencesState
    @Binding var recordingIdentifier: String?
    @Binding var heldModifiers: NSEvent.ModifierFlags
    @Binding var hoveredBadge: String?
    @State private var searchQuery = ""
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        let bindings = keyBindings.state.bindings.values.matching(searchQuery).sorted(by: ShortcutDescriptions.rowOrder)
        let names = ShortcutDescriptions.rowNames(for: keyBindings.state.bindings.values)
        let customized = bindings.filter { $0.source == .userDefined }
        return VStack(spacing: 0) {
            HStack(spacing: 4.5) {
                Image(systemName: "magnifyingglass").font(.system(size: 13)).foregroundStyle(scheme.tone(0.56, 0.44))
                TextField(
                    "", text: $searchQuery,
                    prompt: Text("Type a feature name or shortcut (like “Command E”)").foregroundStyle(
                        scheme.tone(0.5, 0.65))
                )
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 40.5)
            .background(scheme == .dark ? Color.white.opacity(0.10) : .clear)
            ScrollView {
                VStack(spacing: 0) {
                    section("Customized Shortcuts", customized, names: names, isFirst: true)
                    section(
                        "Default Shortcuts", bindings.filter { $0.source == .default }, names: names,
                        isFirst: customized.isEmpty)
                }
            }
        }
        .background(scheme == .dark ? Color.white.opacity(0.01) : .white, in: shape)
        .clipShape(shape)
        .overlay(shape.strokeBorder(scheme.tone(0.86, 0.24), lineWidth: 1))
    }

    @ViewBuilder
    private func section(_ title: String, _ bindings: [KeyBinding], names: [String: String], isFirst: Bool) -> some View
    {
        if !bindings.isEmpty {
            if isFirst { ShortcutsDivider() }
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(scheme.tone(0.5, 0.6))
                .padding(.leading, 16)
                .frame(maxWidth: .infinity, minHeight: 27, alignment: .leading)
            if isFirst { ShortcutsDivider() }
            VStack(spacing: 0) {
                ForEach(bindings) { binding in
                    ShortcutRow(
                        keyBindings: keyBindings, state: state, binding: binding,
                        name: names[binding.id] ?? binding.action.name, isLast: binding.id == bindings.last?.id,
                        recordingIdentifier: $recordingIdentifier, heldModifiers: $heldModifiers,
                        hoveredBadge: $hoveredBadge)
                }
            }
            .padding(.top, isFirst ? 10 : 4.5)
            .padding(.bottom, 20)
        }
    }
}

struct ShortcutsDivider: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View { scheme.tone(0.93, 0.30).frame(height: 1) }
}

extension ColorScheme {
    func tone(_ light: Double, _ dark: Double) -> Color { Color(white: self == .dark ? dark : light) }
}
