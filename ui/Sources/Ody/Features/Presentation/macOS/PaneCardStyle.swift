import SwiftUI

struct PaneContentArea<Content: View>: View {
    let frame: PaneFrame
    let barHeight: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        Color.clear.overlay(alignment: .topLeading) {
            content.frame(
                width: frame.isVertical ? nil : frame.restingLength,
                height: frame.isVertical ? frame.restingLength.map { $0 - barHeight } : nil)
        }
    }
}

struct PaneCardStyle: ViewModifier {
    let frame: PaneFrame
    let focusColor: Color
    @Environment(\.windowColorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let dark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: frame.inSplit ? 10 : 6, style: .continuous)
        content
            .background(dark ? Color.black : .white)
            .clipShape(shape)
            .overlay {
                if frame.isDropTarget {
                    shape.strokeBorder(focusColor, lineWidth: 3)
                } else if frame.isFocused {
                    shape.strokeBorder(focusColor, lineWidth: 2)
                }
            }
            .background {
                shape
                    .padding(1)
                    .shadow(
                        color: frame.isFocused
                            ? (dark ? .white.opacity(0.44) : .black.opacity(0.17)) : .black.opacity(0.16),
                        radius: frame.isFocused ? 9.5 : 4)
            }
    }
}

struct PageCardStyle: ViewModifier {
    let fill: Color
    let isDropTarget: Bool
    let focusColor: Color

    func body(content: Content) -> some View {
        content
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay {
                if isDropTarget { RoundedRectangle(cornerRadius: 6).strokeBorder(focusColor, lineWidth: 3) }
            }
            .background {
                RoundedRectangle(cornerRadius: 5)
                    .padding(1)
                    .shadow(color: .black.opacity(0.3), radius: 4, y: 1)
                    .mask {
                        Rectangle()
                            .padding(-20)
                            .overlay { RoundedRectangle(cornerRadius: 6).blendMode(.destinationOut) }
                            .compositingGroup()
                    }
            }
    }
}
