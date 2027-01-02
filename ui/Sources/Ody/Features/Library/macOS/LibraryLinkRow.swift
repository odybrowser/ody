import SwiftUI

struct LibraryLinkRow<Actions: View, Menu: View>: View {
    let title: String
    let address: String
    var detail: String? = nil
    let icon: NSImage?
    let open: () -> Void
    @ViewBuilder let actions: () -> Actions
    @ViewBuilder let menu: () -> Menu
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
                Text(title)
                    .font(.system(size: 13.5))
                    .foregroundStyle(Color.primary.opacity(hovering ? 1 : 0.9))
                    .lineLimit(1)
                    .truncationMode(.tail)
                if !address.isEmpty || detail != nil {
                    HStack(spacing: 8) {
                        Text(address)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        if let detail {
                            Text(detail)
                                .lineLimit(1)
                                .fixedSize()
                                .opacity(0.75)
                        }
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(Color.primary.opacity(0.6))
                }
            }
            Spacer(minLength: 0)
            if hovering {
                HStack(spacing: 4, content: actions)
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
        .onTapGesture(perform: open)
        .onHover { hovering = $0 }
        .odyToolTip(title, delay: OdyToolTipConfiguration.rowDelay)
        .contextMenu(menuItems: menu)
    }
}

struct LibraryRowButton: View {
    let title: String
    let symbol: String
    var weight = Font.Weight.regular
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13.5, weight: weight))
                .frame(width: 28, height: 28)
        }
        .accessibilityLabel(title)
        .odyToolTip(title, priority: 1)
    }
}
