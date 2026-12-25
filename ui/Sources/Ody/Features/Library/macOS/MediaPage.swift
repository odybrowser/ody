import AppKit
import OdyApplication
import SwiftUI

struct MediaPage: View {
    let library: LibraryViewModel
    @State private var items: [MediaItem] = []
    @State private var refresh = 0
    @State private var search = ""

    private var files: [DownloadedFile] {
        library.downloads.finishedFiles
    }

    private struct MediaSources: Equatable {
        let files: [DownloadedFile]
        let captures: [MediaItem]
        let refresh: Int
    }

    private var visible: [MediaItem] { library.visibleMedia(items, matching: search) }

    var body: some View {
        VStack(spacing: 0) {
            LibrarySearchHeader(prompt: "Search Media…", search: $search)
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 4) {
                    ForEach(visible) { item in
                        MediaTile(item: item, revision: library.captures.revisions[item.file]) {
                            library.perform(.previewMedia(item, among: visible))
                        }
                        .contextMenu { MediaActions(library: library, item: item) }
                    }
                }.padding(.horizontal, 8)
                if visible.isEmpty {
                    Text(search.isEmpty ? "No media yet" : "No matching media").foregroundStyle(.secondary).padding(
                        .top, 40)
                }
            }
        }
        .task(id: MediaSources(files: files, captures: library.captures.items, refresh: refresh)) {
            await load(files)
        }
        .task(id: MediaItem.screenshotDirectory) {
            for await _ in MediaItem.changes(in: MediaItem.screenshotDirectory) { refresh += 1 }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refresh += 1
        }
    }

    private func load(_ files: [DownloadedFile]) async {
        let directory = MediaItem.screenshotDirectory
        let captures = library.captures.items
        let found = await Task.detached(priority: .utility) {
            MediaItem.discover(files: files, screenshots: directory, saved: captures)
        }
        .value
        if !Task.isCancelled { items = found }
    }
}
