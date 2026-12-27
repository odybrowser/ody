import Foundation

struct SidebarSplitViewData: Hashable {
    enum LayoutOrientation: String, Codable {
        case horizontal
        case vertical
    }

    static let maxNumberSplit = 4

    var itemWidthFactors: [UUID: CGFloat] = [:]
    var layoutOrientation = LayoutOrientation.horizontal
    var title: String?
    var icon: String?

    func shares(of tabIDs: [UUID]) -> [CGFloat] {
        let known = tabIDs.compactMap { itemWidthFactors[$0] }
        let rest = max(1 - known.reduce(0, +), 0) / CGFloat(max(tabIDs.count - known.count, 1))
        let shares = tabIDs.map { itemWidthFactors[$0] ?? rest }
        let total = shares.reduce(0, +)
        return total > 0 ? shares.map { $0 / total } : tabIDs.map { _ in 1 / CGFloat(tabIDs.count) }
    }
}

extension SidebarSplitViewData: Codable {
    private enum Key: String, CodingKey { case itemWidthFactors, layoutOrientation, customInfo }
    private struct CustomInfo: Codable { var icon: String? }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        layoutOrientation =
            try values.decodeIfPresent(LayoutOrientation.self, forKey: .layoutOrientation) ?? .horizontal
        icon = try values.decodeIfPresent(CustomInfo.self, forKey: .customInfo)?.icon
        guard values.contains(.itemWidthFactors) else { return }
        var factors = try values.nestedUnkeyedContainer(forKey: .itemWidthFactors)
        while !factors.isAtEnd { itemWidthFactors[try factors.decode(UUID.self)] = try factors.decode(CGFloat.self) }
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: Key.self)
        try values.encode(layoutOrientation, forKey: .layoutOrientation)
        if let icon { try values.encode(CustomInfo(icon: icon), forKey: .customInfo) }
        var factors = values.nestedUnkeyedContainer(forKey: .itemWidthFactors)
        for (id, factor) in itemWidthFactors.sorted(by: { $0.key.uuidString < $1.key.uuidString }) {
            try factors.encode(id)
            try factors.encode(factor)
        }
    }
}
