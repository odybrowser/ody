package struct WriteFailure: Equatable, Sendable {
    package let revision: Revision
    package let attempts: Int
    package let reason: String
}
