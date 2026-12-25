import OdyApplication
import SwiftUI

struct DownloadPreviewView: View {
    let library: LibraryViewModel
    let entry: DownloadItem

    var body: some View {
        FilePreviewCard(file: entry.file, close: { library.perform(.closePreview) }) { header }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                library.perform(.closePreview)
            } label: {
                Image(systemName: "xmark")
            }
            .odyToolTip("Close")
            FilePreviewNavigation(library: library)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.name)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(DownloadText.age(entry.startedAt))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Menu {
                DownloadMenu(library: library, entry: entry, surface: .preview)
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .fixedSize()
            if let app = entry.application {
                Button("Open in \(app)") {
                    library.perform(.download(.open, entry.id))
                    library.perform(.closePreview)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
