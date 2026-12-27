import OdyIdentity

package struct TabLayout: Hashable, Sendable, Codable {
    package enum Orientation: String, Hashable, Sendable, Codable {
        case horizontal
        case vertical
    }

    package var orientation: Orientation
    package var proportions: [ContentID: Double]

    package init(orientation: Orientation = .horizontal, proportions: [ContentID: Double] = [:]) {
        self.orientation = orientation
        self.proportions = proportions
    }

    package func shares(of contents: [ContentID]) -> [Double] {
        let known = contents.compactMap { proportions[$0] }
        let rest = max(1 - known.reduce(0, +), 0) / Double(max(contents.count - known.count, 1))
        let shares = contents.map { proportions[$0] ?? rest }
        let total = shares.reduce(0, +)
        return total > 0 ? shares.map { $0 / total } : contents.map { _ in 1 / Double(contents.count) }
    }
}
