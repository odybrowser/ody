import AppKit
import OdyApplication
import SwiftUI

struct PreviewContent: View {
    let library: LibraryViewModel

    var body: some View {
        if let file = library.previewedMedia {
            MediaPreview(library: library, item: file)
        } else if let entry = library.previewedDownload {
            DownloadPreviewView(library: library, entry: entry)
        }
    }
}

struct FilePreviewNavigation: View {
    let library: LibraryViewModel
    var body: some View {
        ForEach([-1, 1], id: \.self) { offset in
            let next = library.adjacentPreview(offset)
            Button {
                if let next { library.perform(.preview(next.id)) }
            } label: {
                Image(systemName: offset < 0 ? "chevron.left" : "chevron.right")
            }.disabled(next == nil).accessibilityLabel(offset < 0 ? "Previous" : "Next")
        }
    }
}

struct FilePreviewCard<Header: View>: View {
    let file: URL?
    var captureTitle: String?
    let close: () -> Void
    @ViewBuilder let header: Header
    var body: some View {
        GeometryReader { geometry in
            let outline = RoundedRectangle(cornerRadius: 16, style: .continuous)
            ZStack {
                Backdrop(onClick: close, color: NSColor.black.withAlphaComponent(0.7))
                KeyTrap(onReturn: {}, onEscape: close)
                VStack(spacing: 0) {
                    header.frame(height: 46).background(.regularMaterial)
                    if let file, let captureTitle, let image = imageFile(file) {
                        CapturePreviewImage(image: image, title: captureTitle).padding(16)
                    } else if let file {
                        FileView(file: file).padding(16)
                    }
                }
                .background {
                    if captureTitle != nil { Color(white: 0.055) } else if let file { BlurredCopy(file: file) }
                }
                .clipShape(outline)
                .contentShape(outline)
                .frame(
                    width: max(geometry.size.width * 0.8 - 50, 100), height: max(geometry.size.height * 0.8 - 50, 100))
            }
        }
    }
}
