import OdyApplication
import SwiftUI

struct ArchiveRow: View {
    let entry: ArchiveEntry
    let icon: NSImage?
    let peek: () -> Void
    let restore: () -> Void
    let delete: () -> Void

    var body: some View {
        LibraryLinkRow(title: entry.title, address: entry.address, icon: icon, open: peek) {
            LibraryRowButton(title: "Delete", symbol: "trash", action: delete)
            LibraryRowButton(title: "Restore", symbol: "arrow.uturn.backward", weight: .medium, action: restore)
        } menu: {
            Button("Restore", action: restore)
            Button("Delete", action: delete)
        }
    }
}
