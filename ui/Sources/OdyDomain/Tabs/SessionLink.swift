import OdyIdentity

package struct SessionLink: Hashable, Sendable, Codable {
    package let session: TabSessionID
    package let window: WindowID?
    package let generation: UInt64

    package init(session: TabSessionID, window: WindowID?, generation: UInt64) {
        self.session = session
        self.window = window
        self.generation = generation
    }
}
