import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

struct SpaceManagementCollectionViewItem: View {
    let features: WindowFeatures
    let sidebar: WindowSidebar
    let chrome: any SidebarRowChrome
    let layout: WindowLayoutController
    let space: SpaceEntry
    var moved: ((CGSize) -> Void)?
    var dropped: (() -> Void)?
    @State private var isPickingIcon = false
    @State private var isEditingName = false
    @Environment(\.windowColorScheme) private var windowColorScheme

    var body: some View {
        let spaceTheme = features.spaces.theme(of: space.id)
        let background = spaceTheme.background[windowColorScheme]
        let appearance = background.contentOverBackgroundAppearance
        let theme = Theme(palette: spaceTheme.semanticColorPalette[appearance.colorScheme], appearance: appearance)
        let rows = features.spacePages.cardRows(of: space.id)
        let global = space.isShared
        VStack(alignment: .leading, spacing: 0) {
            if global {
                SpaceManagementCardHeader(
                    features: features, space: space, isPickingIcon: $isPickingIcon, isEditingName: $isEditingName
                )
                .padding([.horizontal, .top], 8)
            } else {
                ProfileIndicatorView(features: features, space: space)
                    .frame(height: 37, alignment: .top)
                    .padding([.horizontal, .top], 8)
            }
            ScrollView {
                VStack(spacing: 1) {
                    ForEach(rows.pinned) { pinned in
                        switch (pinned.kind, pinned.item) {
                        case (.tab(let content), _):
                            row(content, depth: pinned.depth)
                        case (.folder(let isExpanded, let isPeeked), .folder(let folder)):
                            FolderRowView(
                                sidebar: sidebar, chrome: chrome, layout: layout, folder: folder, space: space.id,
                                depth: pinned.depth, isExpanded: isExpanded, isPeeked: isPeeked, place: .card
                            )
                            .transition(.opacity)
                        case (.split(let contents), _):
                            ForEach(contents, id: \.self) { row($0, depth: pinned.depth) }
                        default:
                            EmptyView()
                        }
                    }
                    if global, !rows.ordinary.isEmpty {
                        ClearDivider(features: features, space: space.id, showsClear: true, inCard: true)
                    }
                    ForEach(rows.ordinary, id: \.self) { row($0) }
                }
                .padding([.horizontal, .bottom], 8)
                .animation(
                    .timingCurve(0.25, 0.1, 0.25, 1, duration: 0.12),
                    value: rows.pinned.map(\.id) + rows.ordinary.map { ItemID.tab(TabID($0.rawValue)) }
                )
                .background { SpaceScroller() }
            }
            footer(isDark: appearance == .dark)
        }
        .environment(\.colorScheme, appearance.colorScheme)
        .environment(\.theme, theme)
        .background {
            WindowSurface(background: background, renderer: .swiftUI)
                .environment(\.colorScheme, appearance.colorScheme)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .background {
            let presentation = features.spaces.styling
            SpaceStyleEditorAnchor(
                isPresented: presentation?.space == space.id && presentation?.origin == .library,
                atPointer: true,
                onClose: { [features] in features.spaces.dismissStyleEditor() }
            ) { WindowSpaceStyleEditorView(spaces: features.spaces) }
        }
        .background {
            let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
            ShadowView(shape: shape, color: .black.opacity(0.15), radius: 12, y: 1)
                .background {
                    shape.fill(appearance.colorScheme == .dark ? Color.black.opacity(0.5) : .white.opacity(0.85))
                }
        }
    }

    private func footer(isDark: Bool) -> some View {
        HStack(spacing: 0) {
            SpaceManagementDraggerView()
                .gesture(
                    DragGesture(minimumDistance: 3, coordinateSpace: .named(SpaceManagementDrag.space))
                        .onChanged { moved?($0.translation) }
                        .onEnded { _ in dropped?() }
                )
            Spacer(minLength: 0)
            PointerMenuButton {
                SpaceMenu(
                    commands: features.commands, spaces: features.spaces, profiles: features.profiles, space: space,
                    inLibrary: true, changeIcon: { isPickingIcon = true }, rename: { isEditingName = true },
                    editTheme: { features.spaces.presentStyleEditor(for: space.id, from: .library) }
                )
                .make()
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12, weight: .bold))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(SpaceManagementControlStyle())
            .odyToolTip("More options")
            .accessibilityLabel("More options")
        }
        .foregroundStyle(isDark ? Color.white.opacity(0.55) : .black.opacity(0.5))
        .padding(8)
    }

    private func row(_ content: ContentID, depth: Int = 0) -> some View {
        TabRow(
            sidebar: sidebar, chrome: chrome, layout: layout, item: .tab(TabID(content.rawValue)), content: content,
            space: space.id, depth: depth, place: .card
        )
        .transition(.opacity)
    }
}
