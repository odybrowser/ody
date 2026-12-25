import OdyApplication
import QuickLookThumbnailing
import SwiftUI
import UniformTypeIdentifiers

struct DownloadIcon: View {
    let entry: DownloadItem
    @State private var thumbnail: NSImage?

    var body: some View {
        Group {
            if entry.hasEnded {
                RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.1))
            } else if let thumbnail {
                Image(nsImage: thumbnail).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 3))
            } else if let file = entry.file {
                Image(nsImage: NSWorkspace.shared.icon(for: UTType(filenameExtension: file.pathExtension) ?? .data))
                    .resizable()
            }
        }
        .task(id: entry.status) {
            guard entry.isFinished, let file = entry.file else { return }
            let request = QLThumbnailGenerator.Request(
                fileAt: file, size: CGSize(width: 64, height: 64), scale: 2, representationTypes: .thumbnail)
            thumbnail = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage
        }
    }
}

struct DownloadRing: View {
    let progress: Double
    let size: CGFloat

    var body: some View {
        Circle()
            .fill(.white)
            .overlay {
                Image(systemName: "arrow.down")
                    .font(.system(size: size * 0.5, weight: .heavy))
                    .foregroundStyle(.blue)
            }
            .overlay {
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(.blue, style: StrokeStyle(lineWidth: size * 0.14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: size, height: size)
            .animation(.linear(duration: 0.3), value: progress)
    }
}
