import OdyDomain
import SwiftUI

struct FloatingSidebarBackgroundView<Sidebar: View>: View {
    private static var cornerRadius: CGFloat { if #available(macOS 26, *) { 12 } else { 8 } }

    let background: WindowTheme.Background
    let next: WindowSurface.Next?
    let windowSize: CGSize
    let isFloating: Bool
    let isPanel: Bool
    @ViewBuilder let sidebar: Sidebar

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: isFloating ? Self.cornerRadius : 0)
        let inset = isFloating ? WindowLayoutController.floatingInset : 0
        sidebar
            .background {
                if isPanel {
                    WindowSurface(
                        background: background, next: next,
                        window: CGRect(origin: CGPoint(x: -inset, y: -inset), size: windowSize)
                    )
                    .transition(.identity)
                }
            }
            .clipShape(shape)
            .overlay {
                if isFloating { shape.strokeBorder(.white.opacity(0.3)) }
            }
            .background {
                if isFloating {
                    shape
                        .fill(.black)
                        .shadow(color: .black.opacity(0.16), radius: 4, y: 1)
                        .mask {
                            Rectangle()
                                .padding(-16)
                                .overlay { shape.blendMode(.destinationOut) }
                                .compositingGroup()
                        }
                }
            }
            .padding([.top, .leading, .bottom], inset)
    }
}
