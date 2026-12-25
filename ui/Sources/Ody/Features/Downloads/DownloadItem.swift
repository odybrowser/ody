import Foundation

package struct DownloadContext: Hashable, Sendable {
    package let profileID: UUID
    package let isIncognito: Bool

    package init(profileID: UUID, isIncognito: Bool = false) {
        self.profileID = profileID
        self.isIncognito = isIncognito
    }
}

package struct DownloadItem: Identifiable, Equatable, Sendable {
    package enum Status: Sendable {
        case notStarted, inProgress, paused, finished, failed, cancelled
    }

    package let id: String
    package let context: DownloadContext
    package var status: Status
    package var receivedBytes: Int64
    package var totalBytes: Int64?
    package var secondsRemaining: Int?
    package var file: URL?
    package var sourceDomain: String?
    package var startedAt: Date
    package var kind: DownloadKind?

    package init(
        id: String, context: DownloadContext, status: Status, receivedBytes: Int64 = 0, totalBytes: Int64? = nil,
        secondsRemaining: Int? = nil, file: URL? = nil, sourceDomain: String? = nil, startedAt: Date = .now,
        kind: DownloadKind? = nil
    ) {
        self.id = id
        self.context = context
        self.status = status
        self.receivedBytes = receivedBytes
        self.totalBytes = totalBytes
        self.secondsRemaining = secondsRemaining
        self.file = file
        self.sourceDomain = sourceDomain
        self.startedAt = startedAt
        self.kind = kind
    }
}

extension DownloadItem {
    package var name: String { file?.lastPathComponent ?? "" }
    package var isRunning: Bool { status == .inProgress || status == .paused }
    package var isFinished: Bool { status == .finished }
    package var hasEnded: Bool { status == .cancelled || status == .failed }
    package var fileExists: Bool { file.map { FileManager.default.fileExists(atPath: $0.path) } ?? false }

    package var fraction: Double {
        guard let totalBytes, totalBytes > 0 else { return 0 }
        return min(1, Double(receivedBytes) / Double(totalBytes))
    }

    package var menuKind: String {
        kind?.name ?? file.map(\.pathExtension).flatMap { $0.isEmpty ? nil : $0 } ?? "File"
    }
}
