import AppKit
import ODK
import OdyApplication
import UniformTypeIdentifiers

extension DownloadItem {
    init(_ download: Download, in context: DownloadContext) {
        self.init(
            id: download.id, context: context, status: Status(download.status),
            receivedBytes: download.receivedBytes, totalBytes: download.totalBytes,
            secondsRemaining: download.secondsRemaining, file: download.file, sourceDomain: download.sourceDomain,
            startedAt: download.startedAt, kind: download.file.flatMap(DownloadKind.init(file:)))
    }

    var application: String? {
        guard let file, let app = NSWorkspace.shared.urlForApplication(toOpen: file) else { return nil }
        return FileManager.default.displayName(atPath: app.path).replacingOccurrences(of: ".app", with: "")
    }
}

extension DownloadItem.Status {
    init(_ status: Download.Status) {
        self =
            switch status {
            case .notStarted: .notStarted
            case .inProgress: .inProgress
            case .paused: .paused
            case .finished: .finished
            case .failed: .failed
            case .cancelled: .cancelled
            }
    }
}

extension DownloadKind {
    private static let types: [(UTType, DownloadKind)] = [
        (.image, .image), (.diskImage, .diskImage), (.pdf, .pdf), (.video, .video), (.movie, .movie),
        (.audio, .audio), (.zip, .zipArchive), (.archive, .archive),
    ]

    init?(file: URL) {
        guard let type = UTType(filenameExtension: file.pathExtension),
            let kind = Self.types.first(where: { type.conforms(to: $0.0) })?.1
        else { return nil }
        self = kind
    }
}
