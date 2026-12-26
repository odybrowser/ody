import OdyDomain
import SwiftUI

struct SplitViewCountBadge: View {
    let theme: WindowTheme
    let count: Int
    @Environment(\.windowColorScheme) private var colorScheme

    var body: some View {
        Text("\(count)")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 16, height: 16)
            .background(theme.splitViewFocusColor(dark: colorScheme == .dark), in: RoundedRectangle(cornerRadius: 4))
    }
}
