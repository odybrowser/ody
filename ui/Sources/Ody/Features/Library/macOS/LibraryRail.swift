import OdyApplication
import SwiftUI

struct LibraryRail: View {
    static let width: CGFloat = 112

    let library: LibraryViewModel
    let section: LibrarySection
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            ForEach(library.sections, id: \.self) { item in
                let isPageSelected = item == section
                Button {
                    withAnimation(.spring(response: 0.205, dampingFraction: 1)) {
                        library.perform(.window(.show(item)))
                    }
                } label: {
                    VStack(spacing: 6) {
                        ZStack {
                            if isPageSelected {
                                Image(systemName: item.symbol + ".fill").foregroundStyle(theme.cutout)
                            }
                            Image(systemName: item.symbol)
                                .foregroundStyle(theme.maxContrast.opacity(isPageSelected ? 1 : 0.7))
                        }
                        .font(.system(size: 20))
                        Text(library.title(of: item))
                            .font(.system(size: 11, weight: .semibold))
                    }
                }
                .buttonStyle(PageSidebarItemButtonStyle(isPageSelected: isPageSelected))
                .frame(width: 97, height: 80)
            }
            Spacer()
            HStack {
                Button {
                    library.perform(.window(.exit))
                } label: {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 15, weight: .medium))
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(LibraryIconButtonStyle())
                .accessibilityLabel("Exit Library")
                .odyToolTip("Exit Library")
                Spacer()
            }
        }
        .padding([.leading, .vertical], 8)
        .frame(width: Self.width, alignment: .leading)
        .overlay(alignment: .topLeading) {
            WindowStandardButtonsView()
                .padding(.leading, 16)
                .padding(.top, 21)
        }
    }
}
