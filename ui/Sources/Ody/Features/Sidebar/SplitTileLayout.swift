import Foundation

package enum SplitTileLayout {
    package static func parts(_ count: Int, in size: CGSize) -> [CGRect] {
        guard count > 2 else {
            let part = (size.width - 2 * CGFloat(max(count - 1, 0))) / CGFloat(max(count, 1))
            return (0..<count).map { CGRect(x: CGFloat($0) * (part + 2), y: 0, width: part, height: size.height) }
        }
        let column = (size.width - 2) / 2
        let row = (size.height - 2) / 2
        return (0..<count).map { index in
            let x = CGFloat(index / 2) * (column + 2)
            let alone = index == 2 && count == 3
            return CGRect(
                x: x, y: alone ? 0 : CGFloat(index % 2) * (row + 2), width: column, height: alone ? size.height : row)
        }
    }

    package static func gaps(_ count: Int, in size: CGSize) -> [CGRect] {
        let parts = parts(count, in: size)
        var gaps: [CGRect] = []
        for (a, b) in zip(parts, parts.dropFirst()) where a.maxX < b.minX {
            gaps.append(CGRect(x: a.maxX, y: 0, width: b.minX - a.maxX, height: size.height))
        }
        for (a, b) in zip(parts, parts.dropFirst()) where a.minX == b.minX {
            gaps.append(CGRect(x: a.minX, y: a.maxY, width: a.width, height: b.minY - a.maxY))
        }
        return gaps
    }
}
