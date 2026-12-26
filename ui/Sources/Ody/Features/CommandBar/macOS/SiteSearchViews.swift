import AppKit
import ODK
import OdyApplication
import OdyDomain
import SwiftUI

struct SiteSearchPill: View {
    let name: String
    let color: Color

    var body: some View {
        Text(name)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background(color, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .shadow(color: color.opacity(0.3), radius: 4, y: 1)
    }
}

struct CommandBarBounce: GeometryEffect {
    static let duration = 0.2

    var count: Double

    var animatableData: Double {
        get { count }
        set { count = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let progress = count - count.rounded(.down)
        let time = Self.duration / 2 * (1 - abs(2 * progress - 1))
        let frequency = 2 * Double.pi / 0.7
        let decay = 0.9 * frequency
        let damped = frequency * (1 - 0.9 * 0.9).squareRoot()
        let travelled = 1 - exp(-decay * time) * (cos(damped * time) + decay / damped * sin(damped * time))
        let scale = 1 - 0.05 * travelled
        return ProjectionTransform(
            CGAffineTransform(translationX: size.width / 2, y: size.height / 2).scaledBy(x: scale, y: scale)
                .translatedBy(x: -size.width / 2, y: -size.height / 2))
    }
}

struct SiteSearchGlow: View {
    static let duration = 1.2

    let color: Color
    @State private var faded = false

    var body: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(color)
            .blur(radius: faded ? 150 : 0)
            .opacity(faded ? 0 : 1)
            .onAppear { withAnimation(.easeOut(duration: Self.duration)) { faded = true } }
    }
}

struct SiteSearchHint: View {
    private static let label = Color(nsColor: dynamic(0xA8A7A8, 0x656565))
    private static let keyFill = Color(nsColor: dynamic(0xEEEDEE, 0x252525))
    private static let keyText = Color(nsColor: dynamic(0x777677, 0xB5B5B5))

    let name: String
    let enter: () -> Void

    var body: some View {
        Button(action: enter) {
            HStack(spacing: 8) {
                Text("Search \(name)")
                    .foregroundStyle(Self.label)
                Text("Tab")
                    .font(.system(size: 12))
                    .foregroundStyle(Self.keyText)
                    .frame(width: 30, height: 24)
                    .background(Self.keyFill, in: RoundedRectangle(cornerRadius: 4))
            }
            .font(.system(size: 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Search \(name), Tab")
    }
}

private func srgb(_ hex: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

extension NSColor {
    static func siteSearch(_ hex: UInt32) -> NSColor {
        NSColor(
            displayP3Red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

private func dynamic(_ light: UInt32, _ dark: UInt32) -> NSColor {
    NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? srgb(dark) : srgb(light) }
}
