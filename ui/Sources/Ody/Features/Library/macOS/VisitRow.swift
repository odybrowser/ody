import OdyApplication
import SwiftUI

struct VisitRow: View {
    let visit: VisitEntry
    let loadIcon: (URL) async -> NSImage?
    let open: () -> Void
    @State private var icon: NSImage?

    var body: some View {
        let address = ReadableAddress.text(visit.url)
        LibraryLinkRow(
            title: visit.title.isEmpty ? address : visit.title, address: address,
            detail: visit.visitedAt?.formatted(date: .abbreviated, time: .shortened), icon: icon, open: open
        ) {
            LibraryRowButton(title: "Reopen Page", symbol: "arrow.uturn.backward", weight: .medium, action: open)
        } menu: {
            Button("Reopen Page", action: open)
        }
        .task(id: visit.url) { icon = await loadIcon(visit.url) }
    }
}
