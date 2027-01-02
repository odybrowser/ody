import OdyApplication
import SwiftUI

struct LibraryView<SpacesPage: View>: View {
    let library: LibraryViewModel
    let section: LibrarySection
    let width: CGFloat
    let favicon: (UUID) -> NSImage?
    let visitIcon: (URL) async -> NSImage?
    @ViewBuilder let spaces: SpacesPage

    var body: some View {
        HStack(spacing: 0) {
            LibraryRail(library: library, section: section)
            Group {
                switch section {
                case .media: MediaPage(library: library)
                case .downloads: DownloadsPage(library: library)
                case .spaces: spaces
                case .archive: HistoryPage(library: library, favicon: favicon, visitIcon: visitIcon)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .frame(width: width)
        .overlay(alignment: .topLeading) {
            HStack(spacing: 0) {
                LinearGradient(colors: [.white.opacity(0.05), .clear], startPoint: .trailing, endPoint: .leading)
                    .frame(width: LibraryRail.width)
                Color.primary.opacity(0.1).frame(width: 1)
                LinearGradient(colors: [.black.opacity(0.05), .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 32)
            }
            .allowsHitTesting(false)
        }
    }
}
