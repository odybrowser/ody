import OdyCapture
import SwiftUI

struct CaptureCanvas: View {
    static let ink = Color(.sRGB, red: 0.16, green: 0.5, blue: 1)

    let renderer: CaptureRenderer
    let document: CaptureDocument
    let assets: [UUID: CGImage]
    var viewport = CaptureViewport()
    var selected: UUID?
    var highlighted: UUID?
    var hidden: UUID?

    var body: some View {
        Canvas { context, size in
            let transform = viewport.transform(image: renderer.size, in: size)
            let scale = transform.a
            context.concatenate(transform)
            context.draw(Image(decorative: renderer.original, scale: 1), in: CGRect(origin: .zero, size: renderer.size))
            context.withCGContext {
                renderer.draw(document, assets: assets, hiding: hidden, in: $0, includingOriginal: false)
            }
            if let mark = document[highlighted] {
                let bounds = Path(mark.bounds.insetBy(dx: -2 / scale, dy: -2 / scale))
                context.fill(bounds, with: .color(Self.ink.opacity(0.25)))
                context.stroke(bounds, with: .color(Self.ink), lineWidth: 2 / scale)
            }
            guard let mark = document[selected], mark.id != hidden else { return }
            context.stroke(
                Path(mark.outline), with: .color(Self.ink.opacity(mark.tracesStroke ? 0.35 : 0.8)),
                style: StrokeStyle(
                    lineWidth: (mark.tracesStroke ? mark.strokeWidth : 0) + 2 / scale, lineCap: .round,
                    lineJoin: .round))
            for handle in mark.grips(spread: CaptureMark.gripSpread / scale, in: renderer.size) {
                let dot = Path(
                    ellipseIn: CGRect(origin: handle.at, size: .zero).insetBy(dx: -7 / scale, dy: -7 / scale))
                context.fill(dot, with: .color(Self.ink))
                context.stroke(dot, with: .color(.white), lineWidth: 2 / scale)
            }
        }
    }
}
