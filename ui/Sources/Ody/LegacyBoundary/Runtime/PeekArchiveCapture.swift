import Foundation

struct PeekArchiveCapture {
    private var written: [SidebarArchivedTab] = []
    private var replaced: [(index: Int, row: SidebarArchivedTab)] = []

    init() {}

    init(before: [SidebarArchivedTab], after: [SidebarArchivedTab]) {
        let known = Set(before)
        written = after.filter { !known.contains($0) }
        let rewritten = Set(written.map(\.id))
        replaced = before.enumerated().filter { rewritten.contains($0.element.id) }.map { ($0.offset, $0.element) }
    }

    func takenBack(from archive: [SidebarArchivedTab], stillOpen: Set<UUID>) -> [SidebarArchivedTab] {
        var archive = archive
        var removed: Set<UUID> = []
        for row in written where stillOpen.contains(row.id) {
            guard let index = archive.firstIndex(of: row) else { continue }
            archive.remove(at: index)
            removed.insert(row.id)
        }
        for (index, row) in replaced where removed.contains(row.id) {
            archive.insert(row, at: min(index, archive.count))
        }
        return archive
    }
}
