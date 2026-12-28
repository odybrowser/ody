import OdyAdBlocker
import SwiftUI

struct ReloadNudgeView: View {
    let controller: ReloadNudgeController
    let name: String
    @State private var hovering = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .top, spacing: 6) {
                Text(ReloadNudge.title(for: name))
                    .font(.system(size: 13, weight: .semibold))
                    .lineSpacing(2)
                    .padding(.top, 2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: controller.close) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.tertiary)
                        .frame(width: 16, height: 16)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 1)
                .accessibilityLabel("Close")
            }
            Text(ReloadNudge.message)
                .font(.system(size: 13))
                .lineSpacing(2)
                .padding(.top, 2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 158, alignment: .leading)
                .padding(.bottom, 5)
            Button(action: controller.turnOff) {
                Text(ReloadNudge.action)
                    .font(.system(size: 13, weight: .medium))
                    .padding(.vertical, 4)
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity)
                    .frame(height: 26)
                    .background(fill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
        }
        .padding(EdgeInsets(top: 16, leading: 12, bottom: 12, trailing: 12))
        .frame(width: 266)
    }

    private var fill: Color {
        let dark = colorScheme == .dark
        return dark ? .white.opacity(hovering ? 0.18 : 0.12) : .black.opacity(hovering ? 0.08 : 0.05)
    }
}
