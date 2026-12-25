import Foundation

package struct Identifier<Entity>: Hashable, Sendable {
    package let rawValue: UUID

    package init(_ rawValue: UUID) { self.rawValue = rawValue }

    package static func fresh() -> Identifier { Identifier(UUID()) }
}

extension Identifier: Codable {
    package init(from decoder: any Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(UUID.self)
    }

    package func encode(to encoder: any Encoder) throws {
        var value = encoder.singleValueContainer()
        try value.encode(rawValue)
    }
}

extension Identifier: CodingKeyRepresentable {
    package var codingKey: any CodingKey { IdentifierKey(stringValue: rawValue.uuidString) }

    package init?<Key: CodingKey>(codingKey: Key) {
        guard let rawValue = UUID(uuidString: codingKey.stringValue) else { return nil }
        self.rawValue = rawValue
    }
}

extension Identifier: CustomStringConvertible {
    package var description: String { rawValue.uuidString }
}

private struct IdentifierKey: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }

    init(stringValue: String) { self.stringValue = stringValue }

    init?(intValue: Int) { nil }
}
