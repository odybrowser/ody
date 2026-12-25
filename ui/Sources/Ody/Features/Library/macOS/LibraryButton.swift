import OdyApplication
import SwiftUI

struct LibraryButton: View {
    let library: LibraryViewModel
    let shortcut: ARCKeyboardShortcut?

    var body: some View {
        Button {
            library.perform(.window(.show(nil)))
        } label: {
            Image(systemName: "archivebox.fill")
                .font(.system(size: 15, weight: .medium))
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(ChromeButtonStyle())
        .contextMenu { FlyoutSourceMenu(library: library) }
        .accessibilityLabel("View Library")
        .odyToolTip("View Library", shortcut: shortcut)
        .overlay(alignment: .topTrailing) {
            if let progress = library.downloads.progress {
                DownloadRing(progress: progress, size: 13)
                    .offset(x: 5, y: -4)
                    .allowsHitTesting(false)
            }
        }
    }
}

struct FlyoutSourceMenu: View {
    let library: LibraryViewModel

    var body: some View {
        Text("Show Recent Media from:")
        ForEach(FlyoutSource.allCases, id: \.self) { source in
            Toggle(
                source.title,
                isOn: Binding {
                    library.flyoutSources.contains(source)
                } set: { enabled in
                    library.perform(.window(.setFlyoutSource(source, shown: enabled)))
                })
        }
    }
}
