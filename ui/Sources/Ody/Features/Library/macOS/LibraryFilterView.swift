import SwiftUI

struct LibraryFilterView<Content: View>: View {
    let title: String
    let done: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            LibraryFilterHeader(title: title, done: done)
            ScrollView {
                LibraryFilterSections(content: content)
            }
        }
    }
}

struct LibraryFilterHeader: View {
    let title: String
    let done: () -> Void
    @State private var hoveringDone = false

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Color.primary)
            Spacer(minLength: 8)
            Button(action: done) {
                Text("Done")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(Color.primary.opacity(hoveringDone ? 1 : 0.85))
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(
                        Color.primary.opacity(hoveringDone ? 0.15 : 0.09),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
            .onHover { hoveringDone = $0 }
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.vertical, 10)
    }
}

struct LibraryFilterSections<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }
}

struct LibraryFilterSection<Content: View>: View {
    let heading: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(heading)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.primary.opacity(0.75))
            LibraryChipLayout(spacing: 8) {
                content()
            }
        }
    }
}

struct LibraryFilterChip: View {
    let title: String
    var icon: String? = nil
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon {
                    SpaceIconGlyph(icon: icon)
                        .font(.system(size: 13))
                }
                Text(title)
                    .font(.system(size: 13, weight: selected ? .semibold : .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(Color.primary.opacity(selected || hovering ? 1 : 0.8))
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(Color.primary.opacity(selected ? 0.2 : hovering ? 0.12 : 0.08), in: shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(selected ? 0.25 : 0), lineWidth: 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

private struct LibraryChipLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(in: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, origin) in zip(subviews, arrange(in: bounds.width, subviews: subviews).origins) {
            subview.place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: .unspecified)
        }
    }

    private func arrange(in width: CGFloat, subviews: Subviews) -> (size: CGSize, origins: [CGPoint]) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxWidth = max(maxWidth, x - spacing)
        }
        return (CGSize(width: maxWidth, height: y + rowHeight), origins)
    }
}
