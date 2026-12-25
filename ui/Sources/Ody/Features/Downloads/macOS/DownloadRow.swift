import OdyApplication
import SwiftUI

struct DownloadRow: View {
    let library: LibraryViewModel
    let entry: DownloadItem
    @State private var hovering = false

    var body: some View {
        let ended = entry.hasEnded
        HStack(spacing: 12) {
            Group {
                if entry.isRunning {
                    DownloadRing(progress: entry.fraction, size: 26)
                } else {
                    DownloadIcon(entry: entry)
                }
            }
            .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name)
                    .font(.system(size: 13.5))
                    .foregroundStyle(Color.primary.opacity(hovering ? 1 : 0.9))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(
                    DownloadText.subtitle(entry, opening: library.downloads.opensWhenFinished(entry.id))
                )
                .font(.system(size: 12))
                .foregroundStyle(Color.primary.opacity(0.6))
                .lineLimit(1)
                .truncationMode(.tail)
            }
            Spacer(minLength: 0)
            if hovering {
                Menu {
                    DownloadMenu(library: library, entry: entry)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 14, weight: .medium))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .menuStyle(.button)
                .buttonStyle(LibraryIconButtonStyle(cornerRadius: 6))
                .menuIndicator(.hidden)
                .fixedSize()
            }
        }
        .opacity(ended ? 0.5 : 1)
        .padding(.leading, 12)
        .padding(.trailing, 10)
        .frame(height: 56)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(hovering ? 0.1 : 0))
        )
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onTapGesture { library.perform(.activate(entry.id)) }
        .onHover { hovering = $0 }
        .odyToolTip(entry.name, delay: OdyToolTipConfiguration.rowDelay)
        .contextMenu { DownloadMenu(library: library, entry: entry) }
    }
}
