import OdyApplication
import SwiftUI

struct SplitAppTrayVisualEffect: View {
    let favicons: [NSImage?]
    let tileWidth: CGFloat

    var body: some View {
        let side = tileWidth / 5 * 12
        GeometryReader { geometry in
            let parts = SplitTileLayout.parts(favicons.count, in: geometry.size)
            ForEach(Array(favicons.enumerated()), id: \.offset) { index, favicon in
                if let favicon, let image = AppTrayVisualEffect.image(for: favicon) {
                    Image(nsImage: image)
                        .resizable()
                        .frame(width: side, height: side)
                        .position(x: parts[index].midX, y: parts[index].midY)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct SplitAppTrayRing: View {
    let favicons: [NSImage?]
    let tileWidth: CGFloat

    var body: some View {
        SplitAppTrayVisualEffect(favicons: favicons, tileWidth: tileWidth)
            .mask {
                GeometryReader { geometry in
                    ZStack(alignment: .topLeading) {
                        AppTrayRingShape().fill(style: FillStyle(eoFill: true))
                        ForEach(
                            Array(SplitTileLayout.gaps(favicons.count, in: geometry.size).enumerated()), id: \.offset
                        ) {
                            _, gap in
                            Rectangle().frame(width: gap.width, height: gap.height).offset(x: gap.minX, y: gap.minY)
                        }
                    }
                }
            }
    }
}
