import ODK
import OdyApplication
import OdyDomain
import SwiftUI

struct LittlePermissionRequestView: View {
    let prompt: PermissionPrompt<PagePermissionRequest>
    let request: PagePermissionRequest
    let palette: WindowTheme.SemanticColorPalette
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: request.kinds.first?.symbol ?? "hand.raised.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(palette.maxContrastColor.color)
                    .frame(width: 24, height: 24)
                    .background(RoundedRectangle(cornerRadius: 4).fill(palette.background.color))
                Text(PermissionRequestView.question(for: request, site: "this website"))
                    .font(.system(size: 13, weight: .medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Click the \(Image(systemName: "lock.fill")) to change this any time")
                .font(.system(size: 11))
                .foregroundStyle(theme.isDark ? .white : .black.opacity(0.3))
            HStack(spacing: 8) {
                CardButton(title: "Not Now", fill: palette.backgroundExtra.color, isPrimary: false) {
                    prompt.respond(to: request, with: .deny)
                }
                CardButton(title: "Allow", fill: palette.focus.color, isPrimary: true) {
                    prompt.respond(to: request, with: .allow)
                }
            }
        }
        .foregroundStyle(theme.isDark ? .white : .black)
        .padding(16)
        .frame(width: 232, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(palette.backgroundExtra.color)
                .shadow(color: .black.opacity(0.2), radius: 5, y: 3)
        )
        .padding(4)
        .onDisappear { prompt.promptClosed() }
    }

    private struct CardButton: View {
        let title: String
        let fill: Color
        let isPrimary: Bool
        let action: () -> Void
        @State private var isHovered = false
        @Environment(\.theme) private var theme

        var body: some View {
            let ink: Color = theme.isDark ? .white : .black
            let veil = isPrimary ? (theme.isDark ? Color.black.opacity(0.38) : .white.opacity(0.5)) : ink.opacity(0.04)
            Button(action: action) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isPrimary ? .white : ink)
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .background(RoundedRectangle(cornerRadius: 4).fill(veil.opacity(isHovered ? 1 : 0)))
                    .background(RoundedRectangle(cornerRadius: 4).fill(fill))
                    .background(
                        RoundedRectangle(cornerRadius: 4).fill(ink.opacity(theme.isDark ? 0.13 : 0.15)).offset(y: 1)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
        }
    }
}
