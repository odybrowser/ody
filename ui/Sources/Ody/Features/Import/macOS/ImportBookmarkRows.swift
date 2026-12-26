import AppKit
import ODK
import OdyApplication
import SwiftUI

struct BookmarkRows: View {
    let items: [ImportedNode]
    let depth: Int
    var ancestors: [UUID] = []
    var endsList = true
    @Binding var chosen: Set<UUID>

    var body: some View {
        ForEach(items) { item in
            let isLast = endsList && item.id == items.last?.id
            switch item.kind {
            case .tab(let tab):
                BookmarkRow(
                    title: tab.displayTitle, isOn: chosen.contains(item.id), indent: CGFloat(depth) * 12,
                    hasRule: !isLast
                ) {
                    toggle(item)
                }
                .help(tab.url.absoluteString)
            case .folder(let title, _):
                BookmarkFolderRows(
                    item: item, title: ImportedNode.folderTitle(title), depth: depth, ancestors: ancestors,
                    endsList: isLast,
                    chosen: $chosen
                ) { toggle(item) }
            case .split: EmptyView()
            }
        }
    }

    private func toggle(_ item: ImportedNode) {
        if chosen.contains(item.id) {
            chosen.subtract(item.ids + ancestors)
        } else {
            chosen.formUnion(item.ids)
        }
    }
}

struct BookmarkFolderRows: View {
    let item: ImportedNode
    let title: String
    let depth: Int
    let ancestors: [UUID]
    let endsList: Bool
    @Binding var chosen: Set<UUID>
    let toggle: () -> Void
    @State private var isOpen: Bool

    init(
        item: ImportedNode, title: String, depth: Int, ancestors: [UUID], endsList: Bool,
        chosen: Binding<Set<UUID>>, toggle: @escaping () -> Void
    ) {
        self.item = item
        self.title = title
        self.depth = depth
        self.ancestors = ancestors
        self.endsList = endsList
        _chosen = chosen
        self.toggle = toggle
        _isOpen = State(initialValue: depth == 0)
    }

    var body: some View {
        let showsRows = isOpen && !item.children.isEmpty
        BookmarkRow(
            title: title, isOn: chosen.contains(item.id), indent: CGFloat(depth) * 10,
            hasRule: !endsList || showsRows, isOpen: isOpen, open: { isOpen.toggle() }, toggle: toggle)
        if showsRows {
            BookmarkRows(
                items: item.children, depth: depth + 1, ancestors: ancestors + [item.id], endsList: endsList,
                chosen: $chosen)
        }
    }
}

struct BookmarkRow: View {
    let title: String
    let isOn: Bool
    var isSelectAll = false
    var indent: CGFloat = 0
    var hasRule = true
    var isOpen: Bool?
    var open: (() -> Void)?
    let toggle: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: toggle) {
                ImportCheck(isOn: isOn, ring: ImportColor.listAccent).padding(.leading, 17).padding(.bottom, 12)
                    .frame(width: 44.5, height: 40, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityValue(isOn ? "1" : "0")
            .accessibilityAddTraits(.isToggle)
            Button(action: open ?? toggle) {
                HStack(spacing: 6) {
                    if let isOpen {
                        Image(systemName: isOpen ? "folder" : "folder.fill")
                            .font(.system(size: 14)).foregroundStyle(ImportColor.listAccent).frame(width: 19)
                    }
                    Text(title)
                        .font(.system(size: 15, weight: isSelectAll ? .semibold : .regular))
                        .foregroundStyle(isSelectAll ? ImportColor.listAccent : ImportColor.listText)
                        .lineLimit(2).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .padding(.top, 4).padding(.bottom, 16).frame(minHeight: 40).contentShape(Rectangle())
                .overlay(alignment: .bottom) { if hasRule { ImportColor.listRule.frame(height: 1) } }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isOpen == true ? "Collapse \(title)" : "Expand \(title)")
            .accessibilityHidden(isOpen == nil)
            .padding(.leading, indent).padding(.trailing, 16)
        }
    }
}
