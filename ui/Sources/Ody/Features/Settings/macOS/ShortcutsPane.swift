import AppKit
import SwiftUI

struct ShortcutsPane: View {
    let keyBindings: KeyBindingsClient
    @Bindable var state: PreferencesState
    let openExtensionShortcuts: () -> Void
    @State private var recordingIdentifier: String?
    @State private var heldModifiers: NSEvent.ModifierFlags = []
    @State private var hoveredBadge: String?

    var body: some View {
        HStack(alignment: .top, spacing: 15) {
            ShortcutsList(
                keyBindings: keyBindings, state: state, recordingIdentifier: $recordingIdentifier,
                heldModifiers: $heldModifiers, hoveredBadge: $hoveredBadge
            )
            .frame(width: 341)
            ShortcutDetail(
                keyBindings: keyBindings, state: state, recordingIdentifier: recordingIdentifier,
                heldModifiers: heldModifiers, openExtensionShortcuts: openExtensionShortcuts
            )
            .frame(width: 200, alignment: .leading)
        }
        .frame(height: 450)
        .padding(.leading, 64)
        .padding(.top, 85.5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .top) {
            EssentialShortcutsCallout(keyBindings: keyBindings).padding(.top, 20)
        }
        .overlayPreferenceValue(ShortcutBadgeAnchors.self) { anchors in
            GeometryReader { proxy in
                if let id = hoveredBadge, let anchor = anchors[id], let binding = keyBindings.state.bindings[id] {
                    ShortcutConflictCard(binding: binding).position(x: proxy[anchor].midX, y: proxy[anchor].minY - 28)
                }
            }
        }
    }
}
