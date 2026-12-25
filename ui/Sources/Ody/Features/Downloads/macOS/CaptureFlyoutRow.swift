import AppKit
import OdyApplication
import SwiftUI

struct CaptureFlyoutRow: View {
    let library: LibraryViewModel
    let item: MediaItem
    @Environment(\.theme) private var theme
    @State private var hovering = false

    var body: some View {
        Button {
            library.perform(.previewFromFlyout(.media(item.file)))
        } label: {
            HStack(spacing: 12) {
                MediaThumbnail(file: item.file, revision: library.captures.revisions[item.file]) { image in
                    ZStack {
                        RoundedRectangle(cornerRadius: 6).fill(theme.itemFill)
                        if let image { Image(nsImage: image).resizable().scaledToFill() }
                    }
                    .frame(width: 40, height: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                FlyoutLabel(title: item.title, subtitle: DownloadText.age(item.date))
            }
            .padding(.leading, 4).padding(.trailing, 10)
            .frame(height: 48)
            .background(hovering ? theme.itemFill : .clear, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).onHover { hovering = $0 }
        .onDrag { NSItemProvider(contentsOf: item.file) ?? NSItemProvider() }
        .contextMenu { MediaActions(library: library, item: item, inFlyout: true) }
    }
}
