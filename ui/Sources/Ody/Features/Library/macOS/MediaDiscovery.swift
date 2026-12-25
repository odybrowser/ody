import Foundation
import OdyApplication
import UniformTypeIdentifiers

extension MediaItem {
    static var screenshotDirectory: URL {
        let location =
            UserDefaults.standard.persistentDomain(forName: "com.apple.screencapture")?["location"] as? String
        if let location, !location.isEmpty {
            return URL(fileURLWithPath: (location as NSString).expandingTildeInPath, isDirectory: true)
        }
        return URL.desktopDirectory
    }

    static func changes(in directory: URL) -> AsyncStream<Void> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let descriptor = open(directory.path, O_EVTONLY)
            guard descriptor >= 0 else { continuation.finish(); return }
            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: descriptor, eventMask: [.write, .rename, .delete], queue: .global(qos: .utility))
            source.setEventHandler {
                continuation.yield(())
                if !source.data.intersection([.delete, .rename]).isEmpty { continuation.finish() }
            }
            source.setCancelHandler { close(descriptor) }
            continuation.onTermination = { _ in source.cancel() }
            source.resume()
        }
    }

    static func discover(files: [DownloadedFile], screenshots: URL, saved: [MediaItem]) -> [Self] {
        let keys: Set<URLResourceKey> = [
            .isRegularFileKey, .creationDateKey, .contentModificationDateKey, .contentTypeKey,
        ]
        let local =
            (try? FileManager.default.contentsOfDirectory(
                at: screenshots, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles])) ?? []
        let captures = local.filter { file in
            let name = file.lastPathComponent.lowercased()
            return ["cleanshot ", "screenshot ", "screen shot ", "screen recording "].contains(where: name.hasPrefix)
                || getxattr(file.path, "com.apple.metadata:kMDItemIsScreenCapture", nil, 0, 0, 0) >= 0
        }
        let library = Dictionary(uniqueKeysWithValues: saved.map { ($0.file, $0) })
        let owners = Dictionary(
            files.compactMap { entry in entry.privateDownload.map { (canonicalFile(entry.file), $0) } },
            uniquingKeysWith: { first, _ in first })
        return Set((files.map(\.file) + captures + library.keys).map(canonicalFile))
            .compactMap { file -> Self? in
                guard let values = try? file.resourceValues(forKeys: keys), values.isRegularFile == true,
                    let type = values.contentType ?? UTType(filenameExtension: file.pathExtension),
                    type.conforms(to: .image) || type.conforms(to: .movie)
                else { return nil }
                var item =
                    library[file]
                    ?? Self(
                        file: file, date: values.creationDate ?? values.contentModificationDate ?? .distantPast,
                        isMovie: type.conforms(to: .movie))
                item.privateDownload = owners[file]
                return item
            }.sorted(by: newestFirst)
    }
}
