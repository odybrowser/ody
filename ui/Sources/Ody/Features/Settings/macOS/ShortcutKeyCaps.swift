import AppKit
import SwiftUI

struct ShortcutKeyCaps: View {
    let shortcut: ARCKeyboardShortcut?
    let isRecording: Bool
    let onRecordingChanged: (Bool) -> Void
    let onBindingUpdated: (NSEvent.ModifierFlags) -> Void
    let onBindingCommitted: (ARCKeyboardShortcut?) -> Void
    @State private var isHovered = false
    @Environment(\.colorScheme) private var scheme

    private static let blue = Color(red: 0, green: 0.478, blue: 1)
    private static let paleBlue = Color(red: 0.78, green: 0.867, blue: 1)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        Text(shortcut?.symbols.joined() ?? "---")
            .font(.system(size: 13))
            .foregroundStyle(
                isRecording
                    ? (shortcut == nil ? Color(red: 0.667, green: 0.8, blue: 1) : Self.blue)
                    : Color(white: 0.5)
            )
            .padding(.horizontal, 9)
            .frame(minWidth: 64, minHeight: 25)
            .background(.white, in: shape)
            .overlay(
                shape.strokeBorder(
                    isRecording ? Self.blue : isHovered ? Self.paleBlue : Color(white: scheme == .dark ? 0.26 : 0.93),
                    lineWidth: 1)
            )
            .overlay {
                if isRecording {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).inset(by: -4).stroke(
                        Self.paleBlue, lineWidth: 1)
                }
            }
            .overlay {
                KeyboardShortcutInput(
                    onRecordingChanged: onRecordingChanged, onBindingUpdated: onBindingUpdated,
                    onBindingCommitted: onBindingCommitted, onHoverChanged: { isHovered = $0 })
            }
    }
}
