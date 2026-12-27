import SwiftUI

struct ShortcutDetailButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Label(configuration: configuration) }

    private struct Label: View {
        let configuration: Configuration
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.colorScheme) private var scheme

        var body: some View {
            let dark = scheme == .dark
            configuration.label
                .font(.system(size: 13))
                .foregroundStyle(Color(white: dark ? (isEnabled ? 0.9 : 0.40) : (isEnabled ? 0.14 : 0.71)))
                .fixedSize()
                .padding(.horizontal, 12)
                .frame(height: 24)
                .background(
                    Color(white: dark ? (isEnabled ? 0.28 : 0.2) : (isEnabled ? 0.925 : 0.96)),
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
                .opacity(configuration.isPressed ? 0.7 : 1)
        }
    }
}
