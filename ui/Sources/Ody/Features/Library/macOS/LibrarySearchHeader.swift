import SwiftUI

struct LibrarySearchHeader: View {
    let prompt: String
    @Binding var search: String
    var hasFilters = false
    var openFilter: (() -> Void)? = nil
    @State private var hoveringFilter = false

    var body: some View {
        HStack(spacing: 4) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.primary.opacity(0.45))
                TextField(prompt, text: $search)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5))
                if !search.isEmpty {
                    Button {
                        search = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(Color.primary.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, 8)
            .frame(height: 36)
            .background(Color.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            if let openFilter {
                Button(action: openFilter) {
                    HStack(spacing: 5) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                            .font(.system(size: 14, weight: .medium))
                        Text("Filter")
                            .font(.system(size: 13.5, weight: .medium))
                    }
                    .foregroundStyle(Color.primary.opacity(hasFilters || hoveringFilter ? 1 : 0.75))
                    .padding(.horizontal, 10)
                    .frame(height: 36)
                    .background(
                        Color.primary.opacity(hasFilters ? 0.16 : hoveringFilter ? 0.1 : 0.05),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .fixedSize()
                .onHover { hoveringFilter = $0 }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 10)
    }
}
