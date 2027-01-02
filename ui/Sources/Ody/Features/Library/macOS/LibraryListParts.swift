import SwiftUI

struct LibrarySectionHeader: View {
    let title: String
    let isFirst: Bool

    var body: some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Color.primary.opacity(0.75))
            .padding(.horizontal, 4)
            .padding(.top, isFirst ? 8 : 16)
            .padding(.bottom, 4)
    }
}

struct LibraryGroupHeader: View {
    let title: String?
    let isFirst: Bool

    var body: some View {
        if let title {
            LibrarySectionHeader(title: title, isFirst: isFirst)
        } else {
            Color.clear.frame(height: 8)
        }
    }
}

struct LibraryEmptyState: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(Color.primary.opacity(0.45))
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.primary.opacity(0.85))
            Text(message)
                .font(.system(size: 12.5))
                .foregroundStyle(Color.primary.opacity(0.6))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.top, 64)
    }
}
