import AVFoundation
import AppKit
import Quartz
import QuickLookThumbnailing
import SwiftUI
import UniformTypeIdentifiers

struct CapturePreviewImage: View {
    let image: NSImage
    let title: String

    var body: some View {
        GeometryReader { geometry in
            let size = CGSize(width: max(1, geometry.size.width - 20), height: max(1, geometry.size.height - 64))
            let rect = AVMakeRect(aspectRatio: image.size, insideRect: CGRect(origin: .zero, size: size))
            VStack(spacing: 8) {
                Image(nsImage: image).resizable().interpolation(.high)
                    .frame(width: rect.width, height: rect.height)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                Label(title, systemImage: "link")
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1).truncationMode(.middle)
                    .frame(width: rect.width, height: 36)
                    .foregroundStyle(.white.opacity(0.86))
                    .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
            }
            .padding(9)
            .overlay {
                RoundedRectangle(cornerRadius: 17)
                    .strokeBorder(.white.opacity(0.32), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct FileView: View {
    let file: URL

    var body: some View {
        if let image = imageFile(file) {
            Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
        } else {
            QuickLook(file: file)
        }
    }
}

func imageFile(_ file: URL) -> NSImage? {
    UTType(filenameExtension: file.pathExtension)?.conforms(to: .image) == true ? NSImage(contentsOf: file) : nil
}

struct BlurredCopy: View {
    let file: URL
    @State private var image: NSImage?

    var body: some View {
        GeometryReader { geometry in
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .frame(width: geometry.size.width * 0.2, height: geometry.size.height * 0.2)
                    .blur(radius: 30)
                    .scaleEffect(7)
                    .frame(width: geometry.size.width, height: geometry.size.height)
            }
        }
        .background(.black)
        .task(id: file) {
            if let own = imageFile(file) { image = own } else { image = await Self.thumbnail(of: file) }
        }
    }

    private static func thumbnail(of file: URL) async -> NSImage? {
        let request = QLThumbnailGenerator.Request(
            fileAt: file, size: CGSize(width: 512, height: 512), scale: 1, representationTypes: .all)
        return try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage
    }
}

private struct QuickLook: NSViewRepresentable {
    let file: URL

    func makeNSView(context: Context) -> QLPreviewView {
        let view = QLPreviewView(frame: .zero, style: .compact)!
        view.shouldCloseWithWindow = false
        view.autostarts = true
        return view
    }

    func updateNSView(_ view: QLPreviewView, context: Context) {
        if (view.previewItem as? NSURL)?.isEqual(file) != true { view.previewItem = file as NSURL }
    }

    static func dismantleNSView(_ view: QLPreviewView, coordinator: ()) {
        view.close()
    }
}
