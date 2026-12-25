import OdyApplication
import SwiftUI

struct DownloadMenu: View {
    let library: LibraryViewModel
    let entry: DownloadItem
    var surface = DownloadSurface.library

    var body: some View {
        let application = surface == .flyout ? entry.application : nil
        let sections = entry.menu(on: surface, opensInApplication: application != nil)
        ForEach(Array(sections.enumerated()), id: \.offset) { index, section in
            if index > 0 { Divider() }
            ForEach(section, id: \.command) { item in
                Button(title(item.command, application: application)) {
                    library.perform(.download(item.command, entry.id))
                }
                .disabled(!item.isEnabled)
            }
        }
    }

    private func title(_ command: DownloadCommand, application: String?) -> String {
        switch command {
        case .open: surface == .library ? "Open \(entry.noun(on: surface))" : "Open in \(application ?? "")"
        case .copy: "Copy \(entry.noun(on: surface))"
        case .reveal: "Show in Finder"
        case .share(.message): "Send via iMessage"
        case .share(.airDrop): "AirDrop"
        case .cancel: "Cancel Download"
        case .hide: "Hide from \(Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody")"
        case .trash: "Move to Trash"
        }
    }
}
