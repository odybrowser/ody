import CryptoKit
import Foundation

enum DerivedIdentifier {
    static let recoverableWindow = make(UUID(uuid: UUID_NULL), scope: UUID(uuid: UUID_NULL))

    static func make(_ source: UUID, scope: UUID) -> UUID {
        var hasher = SHA256()
        hasher.update(data: Data("org.odybrowser.Ody.legacy-conversion".utf8))
        for value in [source, scope] { withUnsafeBytes(of: value.uuid) { hasher.update(bufferPointer: $0) } }
        var bytes = Array(hasher.finalize().prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x80
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return bytes.withUnsafeBufferPointer { NSUUID(uuidBytes: $0.baseAddress) as UUID }
    }
}
