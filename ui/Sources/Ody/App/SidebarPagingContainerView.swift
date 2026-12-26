import AppKit
import ODK
import OdyApplication
import OdyDomain
import SwiftUI

struct SidebarPagingContainerView: View {
    let model: WindowModel
    let layout: WindowLayoutController
    let showsDownloads: Bool
    @AppStorage(PageToolbar.key) private var showsToolbar = false
    @Environment(\.sidebarDrag) private var drag

    var body: some View {
        let width = layout.sidebarWidth
        let offset = layout.sidebarScrollOffset
        let fade = layout.spaceCreationFade
        let hidesScrollIndicators = layout.isPaging || layout.libraryProgress > 0
        let below: CGFloat = layout.addressFieldShift != nil && !showsToolbar ? SidebarAddressField.height : 0
        let sidebar = model.sidebar
        let spaces = layout.sidebarPages.map { page -> SidebarSpace? in
            if case .space(let id) = page { model.state.space(id) } else { nil }
        }
        let tray = SidebarTray(model: model, layout: layout, showsToolbar: showsToolbar)
        let pager = sidebar.pager(spaces.map { $0.map { SpaceID($0.id) } }) { !tray.extensions(beside: $0).isEmpty }
        let shown = model.features.spaces.creation == nil ? sidebar.shownSpace : nil
        let position = width > 0 ? Double(offset / width) : 0
        ZStack(alignment: .topLeading) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(zip(layout.sidebarPages, spaces)), id: \.0) { _, space in
                    if let space {
                        let current = shown == SpaceID(space.id)
                        SidebarSpacePage(
                            model: model, layout: layout, space: space,
                            hidesScrollIndicators: hidesScrollIndicators, showsDownloads: showsDownloads
                        )
                        .padding(.top, tray.height(above: SpaceID(space.id), drag: current ? drag : nil))
                        .frame(width: width)
                        .allowsHitTesting(current)
                        .accessibilityHidden(!current)
                    } else {
                        Color.clear.frame(width: width)
                    }
                }
            }
            .offset(x: -offset)
            ForEach(pager.extensionRuns) { run in
                let isShown = shown.map(run.spaces.contains) ?? false
                PinnedExtensionsGrid(
                    model: model, layout: layout,
                    actions: sidebar.favorites(of: run.space(showing: shown)).map(tray.extensions) ?? []
                )
                .padding(.top, 8)
                .padding(.horizontal, 8)
                .frame(width: width)
                .offset(x: CGFloat(run.shift(at: position)) * width)
                .allowsHitTesting(isShown)
                .accessibilityHidden(!isShown)
            }
            ForEach(pager.favoriteRuns) { run in
                let isShown = shown.map(run.spaces.contains) ?? false
                let space = run.space(showing: shown)
                if let list = sidebar.favorites(of: space) {
                    FavoritesGrid(
                        sidebar: sidebar, chrome: model.rowChrome, layout: layout, space: space, list: list,
                        drag: isShown ? drag : nil
                    )
                    .frame(width: width)
                    .sidebarDragFrame { if isShown { drag?.grid = $0 } }
                    .padding(.top, tray.extensionsHeight(beside: list))
                    .offset(x: CGFloat(run.shift(at: position)) * width)
                    .allowsHitTesting(isShown)
                    .accessibilityHidden(!isShown)
                }
            }
        }
        .offset(y: below)
        .opacity(fade.map { $0.panel == nil ? 1 - $0.pages : $0.pages } ?? 1)
        .overlay(alignment: .topLeading) {
            if let creation = model.features.spaces.creation, let index = model.features.spaces.creationIndex {
                creationView(creation)
                    .frame(width: width)
                    .offset(x: fade == nil ? CGFloat(index) * width - offset : 0)
                    .opacity(fade.map { Double($0.pages) } ?? 1)
            }
            if let fade, let panel = fade.panel {
                creationView(panel, focusesName: false)
                    .frame(width: width)
                    .opacity(1 - fade.pages)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: width, alignment: .topLeading)
        .clipped()
    }
}

extension SidebarPagingContainerView {
    fileprivate func creationView(_ creation: SpaceCreation, focusesName: Bool = true) -> SpaceCreationView {
        SpaceCreationView(
            spaces: model.features.spaces, profiles: model.features.profiles, creation: creation,
            newProfile: { [model] in ProfileDialogUtils.createProfileForSpaceCreation(in: model) },
            focusesName: focusesName)
    }
}
