import Foundation

struct SidebarMultiSelection: Equatable {
    private var picked: [UUID] = []
    private var range: [UUID] = []
    private(set) var anchorID: UUID?

    func contains(_ id: UUID) -> Bool { picked.contains(id) || range.contains(id) }

    mutating func toggle(_ id: UUID) {
        if contains(id) {
            remove(id)
        } else {
            picked.append(id)
            anchorID = id
        }
    }

    mutating func remove(_ id: UUID) {
        picked.removeAll { $0 == id }
        range.removeAll { $0 == id }
        if anchorID == id { anchorID = nil }
    }

    mutating func select(range ids: [UUID]) {
        range = ids
    }
}
