import OdyIdentity

package struct HeldReferences: Equatable, Sendable {
    private struct Held: Equatable, Sendable {
        let index: Int
        let reference: SpaceReference
    }

    package let available: [SpaceReference]
    private let held: [Held]

    package init(durable: [SpaceReference], unavailable: Set<ContextID>) {
        available = durable.filter { !unavailable.contains($0.context) }
        held = durable.enumerated().filter { unavailable.contains($0.element.context) }.map {
            Held(index: $0.offset, reference: $0.element)
        }
    }

    package var references: [SpaceReference] { held.map(\.reference) }

    package func merged(with directory: [SpaceReference]) -> [SpaceReference] {
        var merged = directory
        for entry in held { merged.insert(entry.reference, at: min(entry.index, merged.count)) }
        return merged
    }
}
