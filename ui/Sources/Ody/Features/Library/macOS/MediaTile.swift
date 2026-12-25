import AppKit
import OdyApplication
import QuickLookThumbnailing
import SwiftUI

struct MediaTile: View {
    let item: MediaItem
    let revision: UUID?
    let open: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.theme) private var theme
    @State private var hovered = false

    var body: some View {
        Button(action: open) {
            ZStack {
                RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(hovered ? 0.12 : 0.035))
                MediaThumbnail(file: item.file, revision: revision) { image in
                    if let image {
                        let thumbnail = Image(nsImage: image).resizable().scaledToFit().padding(3)
                        if item.captureTitle != nil {
                            let expanded = hovered && !reduceMotion
                            thumbnail
                                .overlay {
                                    RoundedRectangle(cornerRadius: 2)
                                        .strokeBorder(
                                            theme.maxContrast.opacity(0.48),
                                            style: StrokeStyle(
                                                lineWidth: 2, lineCap: .round, dash: [5, 5],
                                                dashPhase: expanded ? 5 : 0))
                                }
                                .padding(expanded ? 7 : 10)
                                .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: hovered)
                        } else {
                            thumbnail.background(.white, in: RoundedRectangle(cornerRadius: 2))
                                .shadow(color: .black.opacity(0.24), radius: 4, y: 2)
                                .padding(10)
                        }
                    }
                }
                if item.isMovie {
                    Image(systemName: "play.fill").font(.system(size: 23)).foregroundStyle(.white).shadow(radius: 3)
                }
            }.aspectRatio(1, contentMode: .fit).contentShape(Rectangle())
        }
        .buttonStyle(.plain).odyToolTip(item.title).accessibilityLabel(item.title).onHover { hovered = $0 }
    }
}

struct MediaThumbnail<Content: View>: View {
    let file: URL
    let revision: UUID?
    @ViewBuilder let content: (NSImage?) -> Content
    @State private var image: NSImage?

    var body: some View {
        ZStack { content(image) }.task(id: revision) {
            let request = QLThumbnailGenerator.Request(
                fileAt: file, size: CGSize(width: 160, height: 160), scale: 2, representationTypes: .thumbnail)
            let thumbnail = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage
            if !Task.isCancelled { image = thumbnail }
        }
    }
}
