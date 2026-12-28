import OdyAdBlocker
import SwiftUI

struct ReloadNudgeView: View {
    let controller: ReloadNudgeController
    let popover: ReloadNudgeController.Popover

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .top, spacing: 6) {
                Text(title)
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
            Text(message)
                .font(.system(size: 13))
                .lineSpacing(2)
                .padding(.top, 2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: isNudge ? 158 : 241, alignment: .leading)
                .padding(.bottom, isNudge ? 5 : 11)
            if isNudge {
                ReloadNudgeButton(tint: nil, radius: 8, bleed: 0, action: controller.turnOff) {
                    Text(ReloadNudge.action).font(.system(size: 13, weight: .medium))
                }
            } else {
                HStack(spacing: 5) {
                    ReloadNudgeButton(tint: .red, radius: 10, bleed: 3, action: controller.close) {
                        Image(systemName: "hand.thumbsdown.fill").accessibilityLabel("dislike")
                    }
                    ReloadNudgeButton(tint: .green, radius: 10, bleed: 3, action: controller.close) {
                        Image(systemName: "hand.thumbsup.fill").accessibilityLabel("like")
                    }
                }
            }
        }
        .padding(EdgeInsets(top: 16, leading: 12, bottom: 12, trailing: 12))
        .frame(width: 266)
    }

    private var isNudge: Bool {
        if case .nudge = popover { true } else { false }
    }

    private var title: String {
        switch popover {
        case .nudge(let name): ReloadNudge.title(for: name)
        case .followUp: SiteBlockingFollowUp.title
        }
    }

    private var message: String {
        switch popover {
        case .nudge: ReloadNudge.message
        case .followUp(let name): SiteBlockingFollowUp.message(for: name)
        }
    }
}

private struct ReloadNudgeButton<Label: View>: View {
    let tint: Color?
    let radius: CGFloat
    let bleed: CGFloat
    let action: () -> Void
    @ViewBuilder let label: Label
    @State private var hovering = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            label
                .foregroundStyle(tint ?? .primary)
                .padding(.vertical, 4)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity)
                .frame(height: 26)
                .background {
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill).padding(.vertical, -bleed)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }

    private var fill: Color {
        let dark = colorScheme == .dark
        if let tint { return tint.opacity(hovering ? (dark ? 0.38 : 0.34) : (dark ? 0.3 : 0.26)) }
        return dark ? .white.opacity(hovering ? 0.18 : 0.12) : .black.opacity(hovering ? 0.08 : 0.05)
    }
}
