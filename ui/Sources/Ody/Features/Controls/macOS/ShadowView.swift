import SwiftUI

struct ShadowView<S: Shape>: View {
    let shape: S
    let color: Color
    let radius: CGFloat
    var y: CGFloat = 0

    var body: some View {
        shape
            .shadow(color: color, radius: radius, y: y)
            .mask {
                Rectangle().padding(-(radius * 4 + abs(y)))
                    .overlay { shape.blendMode(.destinationOut) }
                    .compositingGroup()
            }
    }
}
