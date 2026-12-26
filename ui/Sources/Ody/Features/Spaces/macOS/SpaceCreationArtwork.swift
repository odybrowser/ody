import SwiftUI

struct SpaceCreationArtwork: View, Animatable {
    nonisolated var flip: CGFloat
    let glowing: Bool
    @State private var glow = 0.0
    @Environment(\.colorScheme) private var colorScheme

    nonisolated var animatableData: CGFloat {
        get { flip }
        set { flip = newValue }
    }

    var body: some View {
        ZStack {
            if flip < 0.5 {
                ZStack {
                    card("🌴").rotationEffect(.degrees(-12)).offset(x: -15, y: 2)
                    card("📚").rotationEffect(.degrees(12)).offset(x: 15, y: 2)
                    card("💻")
                }
            } else {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(colorScheme == .dark ? Color.white : Color(red: 0.35, green: 0.36, blue: 1))
                    .frame(width: 31, height: 39)
                    .blur(radius: 6)
                    .scaleEffect(1 + 0.4 * glow)
                    .opacity(glowing ? 1 - glow : 0)
                card("🙌")
                    .rotation3DEffect(.degrees(180), axis: (x: 1, y: 0, z: 0))
            }
        }
        .rotation3DEffect(.degrees(180 * flip), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
        .accessibilityHidden(true)
        .onChange(of: glowing) { _, glowing in
            guard glowing else { return }
            withAnimation(.easeOut(duration: 0.45)) { glow = 1 }
        }
    }

    private func card(_ emoji: String) -> some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(.white)
            .strokeBorder(Color(white: 0.9), lineWidth: 0.5)
            .frame(width: 31, height: 39)
            .overlay(Text(emoji).font(.system(size: 15)))
            .shadow(color: .black.opacity(0.15), radius: 1.5, y: 0.5)
    }
}
