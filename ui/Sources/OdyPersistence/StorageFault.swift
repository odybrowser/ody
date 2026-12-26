import Foundation

package enum StorageFault: Error, Equatable, Sendable {
    case newerSchema(Int)
    case wrongIdentity(String)
    case corrupt(String)
    case unreadable(String)
    case invalid(String)
    case revisionGap(stored: UInt64, first: UInt64)
    case exists(String)
    case unsupported(String)
    case digest(String)
    case missing(String)
    case injected

    package var name: String {
        switch self {
        case .newerSchema: "newerSchema"
        case .wrongIdentity: "wrongIdentity"
        case .corrupt: "corrupt"
        case .unreadable: "unreadable"
        case .invalid: "invalid"
        case .revisionGap: "revisionGap"
        case .exists: "exists"
        case .unsupported: "unsupported"
        case .digest: "digest"
        case .missing: "missing"
        case .injected: "injected"
        }
    }
}
