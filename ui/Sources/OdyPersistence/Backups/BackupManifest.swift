import CryptoKit
import Foundation

package struct BackupManifest: Codable, Equatable, Sendable {
    package enum Kind: String, Codable, Sendable {
        case application
        case context
        case quarantined
    }

    package struct File: Codable, Equatable, Sendable {
        package let name: String
        package let kind: Kind
        package let profile: UUID?
        package let bytes: Int
        package let digest: String
        package let revision: UInt64?
        package let counts: [String: Int]
    }

    package static let version = 1

    package var version = BackupManifest.version
    package let id: UUID
    package let createdAt: Date
    package let generation: UUID
    package let reason: String
    package let files: [File]
    package let assets: [String]
}

package struct StoredBackup: Identifiable, Equatable, Sendable {
    package let url: URL
    package let manifest: BackupManifest

    package var id: String { url.lastPathComponent }
    package var date: Date { manifest.createdAt }
}

package struct BackupSummary: Equatable, Sendable, Codable {
    package var spaces = 0
    package var tabs = 0
    package var archive = 0
    package var windows = 0
    package var contexts = 0
    package var quarantined = 0
}

enum FileDigest {
    static func sha256(of url: URL) throws -> (bytes: Int, digest: String) {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        return (data.count, sha256(data))
    }

    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
