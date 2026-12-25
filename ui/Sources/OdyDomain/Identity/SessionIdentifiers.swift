package struct TabSessionID: RawRepresentable, Hashable, Sendable, Codable {
    package let rawValue: Int32

    package init(rawValue: Int32) { self.rawValue = rawValue }
}

package struct BrowserSessionID: RawRepresentable, Hashable, Sendable, Codable {
    package let rawValue: Int32

    package init(rawValue: Int32) { self.rawValue = rawValue }
}

package struct ClosedPageSessionID: RawRepresentable, Hashable, Sendable, Codable {
    package let rawValue: Int32

    package init(rawValue: Int32) { self.rawValue = rawValue }
}
