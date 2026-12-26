import AppKit
import SwiftUI

struct PeekBadge: View {
    private static let emptyFavicon = Color(
        nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? NSColor(displayP3Red: 119 / 255, green: 118 / 255, blue: 130 / 255, alpha: 1)
                : NSColor(displayP3Red: 195 / 255, green: 194 / 255, blue: 196 / 255, alpha: 1)
        })

    let favicon: NSImage?

    var body: some View {
        Group {
            if let favicon {
                Image(nsImage: favicon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 16, height: 16)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            } else {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Self.emptyFavicon)
                    .frame(width: 14, height: 14)
            }
        }
        .frame(width: 24, height: 24)
        .background(ARCUIColor.grayA4, in: RoundedRectangle(cornerRadius: 6))
    }
}

struct TabMuteButton: View {
    let isMuted: Bool
    let toggle: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: toggle) {
            Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(theme.secondaryGlyph)
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isMuted ? "Unmute" : "Mute")
    }
}

struct ShareThisTabButton: View {
    let action: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            Image(systemName: "rectangle.inset.filled.and.person.filled")
                .font(.system(size: 14))
                .foregroundStyle(theme.icon)
        }
        .buttonStyle(CellButtonStyle())
        .accessibilityIdentifier("shareTabButton")
        .odyToolTip("Share this tab instead", priority: 1)
    }
}

struct TabHighlightRing: View {
    let isDeveloper: Bool

    var body: some View {
        GeometryReader { proxy in
            let rect = CGRect(origin: .zero, size: proxy.size).insetBy(dx: 1, dy: 1)
            let path = Path(roundedRect: rect, cornerRadius: 11)
            let count: CGFloat = rect.width < 210 ? 60 : rect.width < 346 ? 80 : 100
            let dash = (2 * rect.width + 2 * rect.height - 88 + 22 * .pi) / count
            ZStack {
                path.stroke(Color(nsColor: .systemYellow), lineWidth: 2)
                path.stroke(
                    isDeveloper ? .black : Color(nsColor: .systemYellow),
                    style: StrokeStyle(lineWidth: 2, dash: [dash, dash])
                )
                .opacity(0.8)
            }
        }
        .allowsHitTesting(false)
    }
}

struct RecordingDot: View {
    var body: some View {
        Circle()
            .fill(Color.red)
            .overlay(Circle().strokeBorder(.white.opacity(0.85), lineWidth: 1.5))
            .frame(width: 8, height: 8)
            .odyToolTip("This tab is using your camera or microphone", priority: 1)
    }
}
