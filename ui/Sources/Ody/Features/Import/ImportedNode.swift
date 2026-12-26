import Foundation

package enum ImportedSection: String, Hashable, Sendable {
    case favorites, pinned, unpinned
}

package struct ImportedTab: Hashable, Sendable {
    package var title: String
    package var url: URL
    package var customTitle: String?
    package var icon: String?
    package var isMuted: Bool?

    package init(title: String, url: URL, customTitle: String? = nil, icon: String? = nil, isMuted: Bool? = nil) {
        self.title = title
        self.url = url
        self.customTitle = customTitle
        self.icon = icon
        self.isMuted = isMuted
    }
}

package struct ImportedSplit: Hashable, Sendable {
    package static let paneLimit = 4

    package var title: String?
    package var icon: String?
    package var isVertical: Bool
    package var widths: [UUID: Double]

    package init(title: String? = nil, icon: String? = nil, isVertical: Bool = false, widths: [UUID: Double] = [:]) {
        self.title = title
        self.icon = icon
        self.isVertical = isVertical
        self.widths = widths
    }
}

package struct ImportedNode: Identifiable, Hashable, Sendable {
    package enum Kind: Hashable, Sendable {
        case tab(ImportedTab)
        case folder(title: String, icon: String?)
        case split(ImportedSplit)
    }

    package static let folderDepthLimit = 7

    package let id: UUID
    package var kind: Kind
    package var children: [ImportedNode]

    package init(id: UUID = UUID(), kind: Kind, children: [ImportedNode] = []) {
        self.id = id
        self.kind = kind
        self.children = children
    }

    package static func tab(
        _ address: String, title: String, customTitle: String? = nil, icon: String? = nil, isMuted: Bool? = nil
    ) -> ImportedNode? {
        guard let url = URL(string: address), ["http", "https"].contains(url.scheme?.lowercased()),
            url.host?.isEmpty == false, url.user == nil, url.password == nil
        else { return nil }
        return ImportedNode(
            kind: .tab(ImportedTab(title: title, url: url, customTitle: customTitle, icon: icon, isMuted: isMuted)))
    }

    package var tab: ImportedTab? {
        if case .tab(let tab) = kind { tab } else { nil }
    }

    package var isFolder: Bool {
        if case .folder = kind { true } else { false }
    }

    package var tabCount: Int { tab == nil ? children.reduce(0) { $0 + $1.tabCount } : 1 }

    package var ids: [UUID] { [id] + children.flatMap(\.ids) }

    package var tabs: [(id: UUID, tab: ImportedTab)] {
        if let tab { return [(id, tab)] }
        return children.flatMap(\.tabs)
    }

    package static func pinned(_ items: [ImportedNode], chosen: Set<UUID>) -> [ImportedNode] {
        items.filter { chosen.contains($0.id) }
            + items.filter { !chosen.contains($0.id) }.flatMap { pinned($0.children, chosen: chosen) }
    }

    package func copied() -> ImportedNode {
        var renamed: [UUID: UUID] = [:]
        return copied(renaming: &renamed)
    }

    private func copied(renaming renamed: inout [UUID: UUID]) -> ImportedNode {
        let children = children.map { $0.copied(renaming: &renamed) }
        var kind = kind
        if case .split(var split) = kind {
            split.widths = Dictionary(
                uniqueKeysWithValues: zip(self.children, children).compactMap { old, new in
                    split.widths[old.id].map { (new.id, $0) }
                })
            kind = .split(split)
        }
        return ImportedNode(kind: kind, children: children)
    }
}
