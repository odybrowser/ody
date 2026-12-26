import OdyDomain

package enum RestoreOutline {
    package static func contents(directory: [SpaceReference], contexts: [ContextRecords]) -> RestoreContents {
        let byContext = Dictionary(contexts.map { ($0.context, $0) }) { first, _ in first }
        var lines: [String] = []
        var spaces = 0
        for reference in directory {
            guard let records = byContext[reference.context], let space = records.spaces[reference.space] else {
                continue
            }
            spaces += 1
            lines.append(space.name)
            lines += rows(in: .container(.favorites(space.id)), of: records, as: "Favorite", depth: 1)
            lines += rows(in: .container(.pinned(space.id)), of: records, as: "Pinned Tab", depth: 1)
            for window in records.windows.sorted(by: { "\($0)" < "\($1)" }) {
                lines += rows(in: .container(.ordinary(space.id, window)), of: records, as: "Tab", depth: 1)
            }
            lines.append("")
        }
        let archived = contexts.reduce(0) { $0 + $1.archive.count }
        lines.append("Archive: \(RestoreContents.count(archived, "tab"))")
        return RestoreContents(
            tabs: contexts.reduce(0) { $0 + $1.tabs.count }, spaces: spaces, outline: lines.joined(separator: "\n"))
    }

    private static func rows(
        in parent: ParentID, of records: ContextRecords, as label: String, depth: Int
    ) -> [String] {
        let indent = String(repeating: "    ", count: depth)
        return records.items(in: parent).flatMap { item -> [String] in
            switch item {
            case .folder(let id):
                ["\(indent)Folder: \(records.folders[id]?.title ?? "")"]
                    + rows(in: .folder(id), of: records, as: label, depth: depth + 1)
            case .tab(let id):
                (records.tabs[id]?.contents ?? []).map { content in
                    let title = records.tabs[id]?.customTitle ?? content.title
                    return "\(indent)\(label): \(title.isEmpty ? content.address?.absoluteString ?? "" : title)"
                }
            }
        }
    }
}
