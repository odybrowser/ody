import ODK
import SwiftUI

struct CrashedPageView: View {
    let page: any Page

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(.secondary)
            Text(message)
                .font(.system(size: 15, weight: .medium))
            Button("Reload") { page.reload() }
                .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.white)
        .environment(\.colorScheme, .light)
    }

    private var message: String {
        switch page.crash {
        case .outOfMemory: "This page ran out of memory"
        case .killed: "This page was closed by the system"
        default: "This page crashed"
        }
    }
}
