import OdyIdentity

struct PendingCreation {
    let generation: UInt64
    let maker: WindowID
    var requesters: [WindowID]
    var restoring = false
}

package enum Ensured: String, Sendable, Codable {
    case held
    case creating
    case joined
    case moved
    case refused
    case deferred
    case unavailable
}
