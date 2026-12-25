import OdyApplication
import SwiftUI

struct DownloadsFlyout: View {
    let library: LibraryViewModel
    let entries: [LibraryFile]

    var body: some View {
        VStack(spacing: 8) {
            ForEach(entries.reversed()) { file in
                switch file {
                case .download(let entry): DownloadFlyoutRow(library: library, entry: entry)
                case .media(let item): CaptureFlyoutRow(library: library, item: item)
                }
            }
        }
        .padding(.leading, 4)
        .padding(.trailing, 12)
        .contentShape(Rectangle())
    }
}

struct FlyoutLabel: View {
    let title: String
    let subtitle: String
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.system(size: 14)).foregroundStyle(theme.foreground)
            Text(subtitle).font(.system(size: 12)).foregroundStyle(theme.foreground.opacity(0.65))
        }
        .lineLimit(1).truncationMode(.tail)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
