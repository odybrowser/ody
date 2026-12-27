import OdyIdentity

package struct SpaceReference: Hashable, Sendable, Codable {
    package let context: ContextID
    package let space: SpaceID

    package init(context: ContextID, space: SpaceID) {
        self.context = context
        self.space = space
    }
}

package struct SpaceDirectory: Equatable, Sendable {
    package private(set) var references: [SpaceReference]

    package init(_ references: [SpaceReference] = []) {
        self.references = references
    }

    package func context(of space: SpaceID) -> ContextID? {
        references.first { $0.space == space }?.context
    }

    package mutating func insert(_ reference: SpaceReference, at index: Int? = nil) {
        guard context(of: reference.space) == nil else { return }
        references.insert(reference, at: min(max(index ?? references.count, 0), references.count))
    }

    package mutating func remove(_ space: SpaceID) {
        references.removeAll { $0.space == space }
    }

    package mutating func move(_ space: SpaceID, to index: Int) {
        guard let from = references.firstIndex(where: { $0.space == space }) else { return }
        let reference = references.remove(at: from)
        references.insert(reference, at: min(max(index, 0), references.count))
    }
}
