import AppKit
import SwiftUI

struct ShortcutRow: View {
    let keyBindings: KeyBindingsClient
    @Bindable var state: PreferencesState
    let binding: KeyBinding
    let name: String
    let isLast: Bool
    @Binding var recordingIdentifier: String?
    @Binding var heldModifiers: NSEvent.ModifierFlags
    @Binding var hoveredBadge: String?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let isSelected = binding.id == state.selectedKeyBindableActionIdentifier
        let inConflict = !binding.conflictingActions.isEmpty
        return HStack(spacing: 10) {
            Button {
                NSApplication.shared.keyWindow?.makeFirstResponder(nil)
                state.selectedKeyBindableActionIdentifier = binding.id
            } label: {
                Text(name).font(.system(size: 13)).lineLimit(1)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if inConflict {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(red: 1, green: 0.224, blue: 0.235))
                    .onHover { hoveredBadge = $0 ? binding.id : hoveredBadge == binding.id ? nil : hoveredBadge }
                    .anchorPreference(key: ShortcutBadgeAnchors.self, value: .bounds) { [binding.id: $0] }
            }
            ShortcutKeyCaps(
                shortcut: binding.unvalidatedShortcut, isRecording: recordingIdentifier == binding.id
            ) { recording in
                heldModifiers = []
                if recording {
                    recordingIdentifier = binding.id
                    state.selectedKeyBindableActionIdentifier = binding.id
                } else if recordingIdentifier == binding.id {
                    recordingIdentifier = nil
                }
            } onBindingUpdated: {
                heldModifiers = $0
            } onBindingCommitted: {
                keyBindings.setShortcut($0, for: binding.id)
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 9)
        .frame(height: 40)
        .background(
            isSelected ? (inConflict ? conflictFill : selectionFill) : .clear,
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .padding(.horizontal, 16)
        .frame(height: 48)
        .overlay(alignment: .bottom) {
            if !isLast { scheme.tone(0.9, 0.25).frame(height: 1).padding(.leading, 24).padding(.trailing, 16) }
        }
        .contextMenu {
            Button("Remove Shortcut") { keyBindings.setShortcut(nil, for: binding.id) }
                .disabled(binding.unvalidatedShortcut == nil)
            Button("Reset Shortcut to Default") { keyBindings.resetToDefault(binding.id) }
                .disabled(binding.source == .default)
            if inConflict {
                Divider()
                RemoveConflictingShortcutsButton(keyBindings: keyBindings, binding: binding)
            }
        }
    }

    private var selectionFill: Color {
        scheme == .dark ? .blue.opacity(0.3) : Color(red: 0.918, green: 0.945, blue: 1)
    }

    private var conflictFill: Color {
        scheme == .dark ? .red.opacity(0.3) : Color(red: 1, green: 0.855, blue: 0.851)
    }
}

struct RemoveConflictingShortcutsButton: View {
    let keyBindings: KeyBindingsClient
    let binding: KeyBinding

    var body: some View {
        let actions = binding.conflictingActions
        Button(actions.count == 1 ? "Remove Conflicting Shortcut" : "Remove Conflicting Shortcuts") {
            for action in actions { keyBindings.setShortcut(nil, for: action.identifier) }
        }
    }
}
