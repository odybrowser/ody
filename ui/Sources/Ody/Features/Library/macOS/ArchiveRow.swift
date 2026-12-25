import OdyApplication
import SwiftUI

struct ArchiveRow: View {
    let entry: ArchiveEntry
    let icon: NSImage?
    let peek: () -> Void
    let restore: () -> Void
    let delete: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if let icon {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color.primary.opacity(0.1))
                }
            }
            .frame(width: 16, height: 16)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(.system(size: 13.5))
                    .foregroundStyle(Color.primary.opacity(hovering ? 1 : 0.9))
                    .lineLimit(1)
                    .truncationMode(.tail)
                if !entry.address.isEmpty {
                    Text(entry.address)
                        .font(.system(size: 12))
                        .foregroundStyle(Color.primary.opacity(0.6))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            Spacer(minLength: 0)
            if hovering {
                HStack(spacing: 4) {
                    Button(action: delete) {
                        Image(systemName: "trash")
                            .font(.system(size: 13.5))
                            .frame(width: 28, height: 28)
                    }
                    .accessibilityLabel("Delete")
                    .odyToolTip("Delete", priority: 1)
                    Button(action: restore) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 13.5, weight: .medium))
                            .frame(width: 28, height: 28)
                    }
                    .accessibilityLabel("Restore")
                    .odyToolTip("Restore", priority: 1)
                }
                .buttonStyle(LibraryIconButtonStyle(cornerRadius: 6))
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 10)
        .frame(height: 56)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(hovering ? 0.1 : 0))
        )
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onTapGesture(perform: peek)
        .onHover { hovering = $0 }
        .odyToolTip(entry.title, delay: OdyToolTipConfiguration.rowDelay)
        .contextMenu {
            Button("Restore", action: restore)
            Button("Delete", action: delete)
        }
    }
}
