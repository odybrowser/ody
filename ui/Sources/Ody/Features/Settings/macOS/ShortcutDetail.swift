import AppKit
import SwiftUI

struct ShortcutDetail: View {
    let keyBindings: KeyBindingsClient
    @Bindable var state: PreferencesState
    let recordingIdentifier: String?
    let heldModifiers: NSEvent.ModifierFlags
    let openExtensionShortcuts: () -> Void
    @Environment(\.colorScheme) private var scheme

    private static let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody"

    private var selected: KeyBinding? {
        state.selectedKeyBindableActionIdentifier.flatMap { keyBindings.state.bindings[$0] }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let binding = selected {
                let recording = recordingIdentifier == binding.id && !heldModifiers.isEmpty
                LargeKeyCaps(
                    symbols: recording
                        ? Array(ARCKeyboardShortcut(key: "", modifiers: heldModifiers).symbols.dropLast())
                        : binding.unvalidatedShortcut?.symbols ?? [],
                    inConflict: !binding.conflictingActions.isEmpty)
                Text(
                    ShortcutDescriptions.rowNames(for: keyBindings.state.bindings.values)[binding.id]
                        ?? binding.action.name
                )
                .font(.system(size: 14, weight: .semibold)).padding(.top, 23)
                caption(ShortcutDescriptions.description(for: binding.id)).padding(.top, 8)
                if binding.unvalidatedShortcut != nil {
                    ShortcutsDivider().padding(.top, 16)
                    Menu {
                        Picker(
                            "",
                            selection: Binding(
                                get: { binding.priority }, set: { keyBindings.setPriority($0, for: binding.id) })
                        ) {
                            ForEach(KeyBinding.Priority.allCases, id: \.self) { Text(Self.title(for: $0)).tag($0) }
                        }
                        .pickerStyle(.inline)
                        .labelsHidden()
                    } label: {
                        Text(Self.title(for: binding.priority))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 9)
                    .padding(.trailing, 24)
                    .frame(width: 143.5, height: 24)
                    .background(scheme.tone(0.925, 0.28), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(alignment: .trailing) {
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.trailing, 9)
                            .allowsHitTesting(false)
                    }
                    .padding(.top, 16)
                    caption(Self.subtitle(for: binding.priority)).padding(.top, 8)
                }
            } else {
                LargeKeyCaps(symbols: ["⌘", LargeKeyCaps.smile], inConflict: false)
                Text("Custom Shortcuts").font(.system(size: 14, weight: .semibold)).padding(.top, 23)
                caption(
                    """
                    Change shortcuts for your favorite actions, and even choose whether \(Self.appName) or a website \
                    takes priority.
                    """
                ).padding(.top, 8)
            }
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                Group {
                    if let binding = selected {
                        Button("Reset Shortcut to Default") { keyBindings.resetToDefault(binding.id) }
                            .disabled(binding.source == .default)
                    } else {
                        resetAllButton
                    }
                }
                .buttonStyle(ShortcutDetailButtonStyle())
                Menu {
                    Button("Remove Shortcut") { selected.map { keyBindings.setShortcut(nil, for: $0.id) } }
                        .disabled(selected?.unvalidatedShortcut == nil)
                    Divider()
                    if let binding = selected, !binding.conflictingActions.isEmpty {
                        RemoveConflictingShortcutsButton(keyBindings: keyBindings, binding: binding)
                    }
                    resetAllButton
                    Button("Extension Shortcuts…", action: openExtensionShortcuts)
                } label: {
                    Image(systemName: "ellipsis")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .frame(width: 24, height: 24)
                .background(scheme.tone(0.925, 0.25), in: Circle())
                .accessibilityLabel("More shortcut options")
            }
        }
    }

    private var resetAllButton: some View {
        Button("Reset All Shortcuts") { keyBindings.resetToDefaults() }
            .disabled(keyBindings.state.userOverrides.isEmpty)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(scheme.tone(0.56, 0.44))
            .fixedSize(horizontal: false, vertical: true)
    }

    private static func title(for priority: KeyBinding.Priority) -> String {
        switch priority {
        case .low: "Prefer Websites"
        case .promptAfterConsumedByWebView: "Use Both"
        case .overrideWebView: "Prefer \(appName)"
        }
    }

    private static func subtitle(for priority: KeyBinding.Priority) -> String {
        switch priority {
        case .low: "When shortcuts conflict, the website wins."
        case .promptAfterConsumedByWebView:
            """
            Press this shortcut once to use the website’s shortcut. Press it twice to use \(appName)’s shortcut.
            """
        case .overrideWebView: "When shortcuts conflict, \(appName) wins."
        }
    }
}
