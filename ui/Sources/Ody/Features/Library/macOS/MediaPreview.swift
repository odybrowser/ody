import AppKit
import OdyApplication
import SwiftUI

struct MediaPreview: View {
    let library: LibraryViewModel
    let item: MediaItem

    var body: some View {
        FilePreviewCard(file: item.file, captureTitle: item.captureTitle, close: { library.perform(.closePreview) }) {
            HStack(spacing: 12) {
                Button {
                    library.perform(.closePreview)
                } label: {
                    Image(systemName: "xmark")
                }.accessibilityLabel("Close")
                FilePreviewNavigation(library: library)
                Text(item.title).lineLimit(1).truncationMode(.middle).fontWeight(.semibold)
                Text(DownloadText.age(item.date)).lineLimit(1).foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Menu {
                    MediaActions(library: library, item: item)
                } label: {
                    Image(systemName: "ellipsis")
                }
                .menuStyle(.button).menuIndicator(.hidden).fixedSize().accessibilityLabel("More")
                Button {
                    let bundle = item.isMovie ? "com.apple.QuickTimePlayerX" : "com.apple.Preview"
                    if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) {
                        NSWorkspace.shared.open([item.file], withApplicationAt: app, configuration: .init()) {
                            _, error in
                            if let error { Task { @MainActor in library.report(error) } }
                        }
                    } else {
                        NSWorkspace.shared.open(item.file)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(item.isMovie ? "Open in QuickTime Player" : "Open in Preview");
                        Image(systemName: "arrow.up.right")
                    }
                }.buttonStyle(.bordered)
            }.buttonStyle(.borderless).padding(.horizontal, 12)
        }
    }
}
