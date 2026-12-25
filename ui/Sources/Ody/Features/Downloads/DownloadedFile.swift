import Foundation

package struct DownloadedFile: Hashable, Sendable {
    package let file: URL
    package let privateDownload: DownloadItem.ID?

    package init(file: URL, privateDownload: DownloadItem.ID? = nil) {
        self.file = file
        self.privateDownload = privateDownload
    }
}
