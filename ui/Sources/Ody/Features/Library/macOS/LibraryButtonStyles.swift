import SwiftUI

struct PageSidebarItemButtonStyle: ButtonStyle {
    let isPageSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        ButtonView(configuration: configuration, isPageSelected: isPageSelected)
    }

    private struct ButtonView: View {
        let configuration: Configuration
        let isPageSelected: Bool
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .foregroundStyle(Color.primary.opacity(isPageSelected ? 1 : 0.7))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.primary.opacity(isPageSelected ? 0.1 : isHovered ? 0.05 : 0))
                        .padding(configuration.isPressed ? 2 : 0)
                        .animation(.spring(response: 0.18, dampingFraction: 0.8), value: configuration.isPressed)
                }
                .contentShape(Rectangle())
                .onHover { isHovered = $0 }
        }
    }
}

struct LibraryIconButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 8

    func makeBody(configuration: Configuration) -> some View {
        HoverBody(configuration: configuration, cornerRadius: cornerRadius)
    }

    private struct HoverBody: View {
        let configuration: Configuration
        let cornerRadius: CGFloat
        @State private var hovering = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            configuration.label
                .foregroundStyle(Color.primary.opacity(hovering || configuration.isPressed ? 1 : 0.7))
                .background(
                    shape.fill(Color.primary.opacity(configuration.isPressed ? 0.14 : hovering ? 0.09 : 0))
                )
                .contentShape(shape)
                .onHover { hovering = $0 }
        }
    }
}
