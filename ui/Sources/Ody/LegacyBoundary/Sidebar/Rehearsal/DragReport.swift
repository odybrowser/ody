#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    struct DragReport: Encodable {
        let label: String
        let isPrivate: Bool
        var isHeld: Bool?
        var target: String?
        var line: [Double]?
        var proposal: String?
        var morph: Double?
        var card: Double?
        var accepted: Bool?
        var dropped: Bool?
        var storedAccepted: Bool?
        var storedDropped: Bool?
        var joins: Int?
        var passedOn: Bool?
        var history: [Int]?

        static func describe(_ placement: DropPlacement) -> String {
            let short = { (id: UUID) in String(id.uuidString.prefix(8)) }
            switch placement {
            case .favorites(_, let index): return "favorites[\(index)]"
            case .list(.pinned, let index): return "pinned[\(index)]"
            case .list(.ordinary(let space), let index): return "ordinary \(short(space.rawValue))[\(index)]"
            case .list(.folder(let folder), let index): return "folder \(short(folder.rawValue))[\(index)]"
            case .into(let folder): return "into \(short(folder.rawValue))"
            case .join(let row, let last):
                return "join \(short(LegacySidebarCommands.id(of: row))) \(last ? "last" : "first")"
            case .panes(let proposal): return describe(proposal)
            }
        }

        static func describe(_ proposal: PaneProposal) -> String {
            let target =
                switch proposal.target {
                case .insert(let index): "insert \(index)"
                case .replace(let index): "replace \(index)"
                }
            return "\(target) \(proposal.orientation == .vertical ? "vertical" : "horizontal")"
        }
    }
#endif
