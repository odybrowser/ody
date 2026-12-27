import OdyIdentity

package enum PaneMetrics {
    package static let handle: Double = 10
    package static let minimum: Double = 220

    package static func lengths(_ shares: [Double], in extent: Double) -> [Double] {
        let room = extent - handle * Double(shares.count - 1)
        return shares.map { max(room * $0, minimum) }
    }

    package static func resized(_ start: [Double], at index: Int, by moved: Double) -> [Double] {
        guard start.indices.contains(index), start.indices.contains(index + 1) else { return start }
        var lengths = start
        let total = start[index] + start[index + 1]
        lengths[index] = min(max(start[index] + moved, minimum), total - minimum)
        lengths[index + 1] = total - lengths[index]
        return lengths
    }

    package static func equalized(_ start: [Double], at index: Int) -> [Double] {
        guard start.indices.contains(index), start.indices.contains(index + 1) else { return start }
        var lengths = start
        lengths[index] = (start[index] + start[index + 1]) / 2
        lengths[index + 1] = lengths[index]
        return lengths
    }

    package static func proportions(_ lengths: [Double], of contents: [ContentID]) -> [ContentID: Double] {
        let total = lengths.reduce(0, +)
        guard total > 0, lengths.count == contents.count else { return [:] }
        return Dictionary(uniqueKeysWithValues: zip(contents, lengths.map { $0 / total }))
    }

    package static func expanded(
        _ content: ContentID, among contents: [ContentID], in extent: Double
    ) -> [ContentID: Double]? {
        let others = Double(contents.count - 1)
        let room = extent - handle * others
        guard contents.contains(content), room > minimum * Double(contents.count) else { return nil }
        let least = minimum / room
        return Dictionary(uniqueKeysWithValues: contents.map { ($0, $0 == content ? 1 - least * others : least) })
    }
}
