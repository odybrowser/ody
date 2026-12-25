package enum DownloadKind: CaseIterable, Sendable {
    case image, diskImage, pdf, video, movie, audio, zipArchive, archive

    package var name: String {
        switch self {
        case .image: "Image"
        case .diskImage: "Disk Image"
        case .pdf: "PDF"
        case .video: "Video"
        case .movie: "Movie"
        case .audio: "Audio"
        case .zipArchive: "Zip Archive"
        case .archive: "Archive"
        }
    }
}
