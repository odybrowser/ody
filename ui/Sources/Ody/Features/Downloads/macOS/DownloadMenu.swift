import OdyApplication
import SwiftUI

struct DownloadMenu: View {
    let library: LibraryViewModel
    let entry: DownloadItem

    var body: some View {
        let downloads = library.downloads
        let finished = entry.isFinished
        Button("Open \(entry.menuKind)") {
            downloads.perform(.open(entry.id))
        }
        .disabled(!finished && !entry.isRunning)
        Button("Copy \(entry.menuKind)") { downloads.perform(.copy(entry.id)) }.disabled(!finished)
        Button("Show in Finder") { downloads.perform(.reveal(entry.id)) }.disabled(!finished)
        Divider()
        if entry.isRunning {
            Button("Cancel Download") { downloads.perform(.cancel(entry.id)) }
            Divider()
        }
        Button("Hide from \(appName)") { library.perform(.hideDownload(entry.id)) }
        if finished { Button("Move to Trash") { downloads.perform(.trash(entry.id)) } }
    }

    private var appName: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody" }
}
