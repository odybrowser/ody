import AppKit
import OdyApplication
import SwiftUI

struct DownloadFlyoutRow: View {
    let library: LibraryViewModel
    let entry: DownloadItem
    @Environment(\.theme) private var theme
    @State private var hovering = false

    var body: some View {
        let finished = entry.isFinished
        HStack(spacing: 12) {
            if entry.isRunning {
                DownloadRing(progress: entry.fraction, size: 32).frame(width: 40, height: 40)
            } else if finished {
                DownloadIcon(entry: entry).frame(width: 40, height: 40)
            }
            FlyoutLabel(title: entry.name, subtitle: library.flyoutSubtitle(entry))
            if entry.isRunning {
                Button {
                    library.perform(.download(.cancel, entry.id))
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel("Cancel Download")
                .odyToolTip("Cancel Download")
            }
        }
        .padding(.leading, 4)
        .padding(.trailing, 10)
        .frame(height: 48)
        .background(hovering ? theme.itemFill : .clear, in: RoundedRectangle(cornerRadius: 10))
        .contentShape(Rectangle())
        .onTapGesture { library.perform(.previewFromFlyout(.download(entry.id))) }
        .onHover { hovering = $0 }
        .onDrag {
            (finished ? entry.file.flatMap { NSItemProvider(contentsOf: $0) } : nil) ?? NSItemProvider()
        }
        .contextMenu { DownloadMenu(library: library, entry: entry, surface: .flyout) }
    }
}
