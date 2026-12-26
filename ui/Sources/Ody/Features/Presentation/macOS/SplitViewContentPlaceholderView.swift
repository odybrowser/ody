import OdyApplication
import SwiftUI

struct SplitViewContentPlaceholderView: View {
    let navigation: NavigationController
    let keyBindings: KeyBindingsClient
    let commandBar: CommandBarController
    @Environment(\.windowColorScheme) private var colorScheme
    @Environment(\.theme) private var theme

    var body: some View {
        let dark = colorScheme == .dark
        VStack(spacing: 0) {
            ZStack {
                HStack(spacing: 0) {
                    NavigationButtons(
                        navigation: navigation, keyBindings: keyBindings, page: nil,
                        size: CGSize(width: 32, height: 24), spacing: 5, showsReload: false)
                    Spacer()
                    Button {
                        commandBar.close()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13))
                            .frame(width: 32, height: 24)
                    }
                    .buttonStyle(ChromeButtonStyle())
                    .accessibilityLabel("Close Split View Pane")
                }
                .padding(.horizontal, 5)
                Text("Search or Enter URL…")
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .foregroundStyle(theme.addressText)
                    .padding(.horizontal, 79)
            }
            .frame(height: 32)
            (dark ? Color.white : .black).opacity(0.05).frame(height: 1)
            Color.clear
        }
        .background(Color.white.opacity(dark ? 0.1 : 0.666))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
