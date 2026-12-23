import DevKit
import SwiftUI

/// Arc's header: the window buttons 13 pt in, centred in a 40 pt row 4 pt below the window's top, then the sidebar
/// toggle at x 77 and back, forward and reload ending 6 pt from the sidebar's edge, 32 pt buttons on the same line,
/// over the URL field. With the toolbar shown the last three are on the page, and the header ends 36 pt down. Ody's
/// own: a sidebar too narrow for all of them drops those three; what Arc's header drops is unknown.
struct SidebarHeader: View {
    let model: WindowModel
    let layout: WindowLayoutController
    @AppStorage(PageToolbar.key) private var showsToolbar = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Button {
                    layout.toggleSidebar()
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 16))
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(ChromeButtonStyle(showsHover: true))
                .accessibilityLabel(sidebarToggleLabel)
                .odyToolTip(sidebarToggleLabel, shortcut: model.keyBindings.state.shortcut(for: "showSidebar"))
                Spacer(minLength: 0)
                if !showsToolbar || model.developerMode.isEnabled(for: model.developerModeURL),
                    layout.sidebarWidth >= 215
                {
                    NavigationButtons(
                        model: model, page: model.frontPage, size: CGSize(width: 32, height: 32), spacing: 2,
                        showsHover: true, developerReload: model.developerMode.isEnabled(for: model.developerModeURL))
                }
            }
            .padding(.leading, 77)
            .padding(.trailing, 6)
            .padding(.top, 7.5)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: showsToolbar ? 36 : 46, alignment: .top)
            .background(WindowDragRegion(onDragStart: layout.holdFloatingSidebarForWindowDrag))
            // As Arc: the Create a Space panel takes the URL field's place. While the panel comes or goes the field
            // goes with the Space's page, taking no room, so neither the page nor the panel moves.
            let shift = layout.addressFieldShift
            if !showsToolbar, model.spaceCreation == nil || shift != nil {
                let fade = layout.spaceCreationFade
                SidebarAddressField(model: model, layout: layout)
                    .padding(.horizontal, 8)
                    .offset(x: shift ?? 0)
                    .opacity(fade.map { $0.panel == nil ? 1 - $0.pages : $0.pages } ?? 1)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .frame(height: shift == nil ? nil : 0, alignment: .top)
                    .allowsHitTesting(shift == nil)
            }
        }
        .overlay(alignment: .topLeading) {
            WindowStandardButtonsView()
                .padding(.leading, 13)
                .padding(.top, 17)
        }
    }

    private var sidebarToggleLabel: String {
        layout.sidebarPresentation == .locked ? "Hide sidebar" : "Lock sidebar"
    }
}

/// Arc's URL field as measured: 36 pt tall, 8 pt in from the sidebar's edges, showing the page's host; pinned
/// extensions that fit beside the host, copy link and Site Controls at its end while the pointer is in the sidebar,
/// or while Site Controls or a permission prompt hangs from it.
struct SidebarAddressField: View {
    static let height: CGFloat = 36

    let model: WindowModel
    let layout: WindowLayoutController
    @State private var showingSiteControls = false
    @State private var hovering = false
    @State private var trailingWidth: CGFloat = 0
    @State private var frame = CGRect.zero
    @Environment(\.theme) private var theme
    @Environment(\.sidebarRevealsControls) private var revealed

    var body: some View {
        let field = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let hasPage = model.address != nil && model.emptySplitViewPaneIndex == nil
        let controlsVisible =
            hasPage
            && (revealed || showingSiteControls || model.permissionPromptBinding(inPeekToolbar: false).wrappedValue)
        let pinned =
            hasPage
            ? PinnedExtensionLayout.addressFieldActions(
                model.pinnedExtensionActions, sidebarWidth: layout.sidebarWidth,
                hasFavorites: model.sidebarContext == .global && !model.favorites.isEmpty, staticButtons: 2)
            : []
        // As Arc: the URL opens the command bar over it to edit it, rather than being edited in place. Ody's own: under
        // the prompt of a split's empty pane it is that pane's empty bar; Arc's wasn't looked at there.
        Button {
            model.openCommandBar(model.emptySplitViewPaneIndex == nil ? .currentTab : .newTab, over: frame)
        } label: {
            // While the Create a Space panel is in, the field shows its Space's, whose page it goes with. As seen
            // in Arc: the prompt while a split's empty pane waits for the command bar.
            AddressFieldLabel(
                label: model.emptySplitViewPaneIndex == nil ? model.addressLabel(in: model.selectedSpaceID) : nil
            )
            .font(.system(size: 13, weight: .medium))
            .lineLimit(1)
            .foregroundStyle(theme.tertiaryText)
            .frame(height: Self.height)
            .mask {
                GeometryReader { geometry in
                    if controlsVisible, trailingWidth > 0, geometry.size.width > 0 {
                        let width = geometry.size.width
                        let end = max(0, (width - trailingWidth - 2) / width)
                        let start = max(0, (width - trailingWidth - 18) / width)
                        LinearGradient(
                            stops: [
                                .init(color: .black, location: 0),
                                .init(color: .black, location: start),
                                .init(color: .clear, location: end),
                                .init(color: .clear, location: 1),
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    } else {
                        Color.black
                    }
                }
            }
            .background {
                field.fill(hovering || model.sidebarContext == .incognito ? theme.itemHoveredFill : theme.itemFill)
                    .animation(.easeOut(duration: 0.12), value: hovering)
            }
            .clipShape(field)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .global)
        } action: {
            frame = $0
        }
        .overlay(alignment: .trailing) {
            if hasPage {
                // As Arc's `CommandBarPlaceholderButtonsView`: 28 pt buttons, radius 9.
                HStack(spacing: 0) {
                    ForEach(pinned) { action in
                        PinnedExtensionButton(
                            model: model, action: action, size: CGSize(width: 28, height: 28))
                    }
                    CopyLinkButton(model: model, size: 28)
                    if model.presentedTabIDs.count > 1 {
                        // As seen in Arc: in a split, Share Split View… takes Site Controls' place, which the
                        // focused pane's bar has. Ody has no sharing, so it is off; the permission prompt still
                        // hangs from here, as Arc's does.
                        Button {
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 14))
                                .frame(width: 28, height: 28)
                        }
                        .buttonStyle(ChromeButtonStyle())
                        .accessibilityLabel("Share Split View…")
                        .disabled(true)
                        .background {
                            Color.clear.popover(
                                isPresented: model.permissionPromptBinding(inPeekToolbar: false), arrowEdge: .bottom
                            ) {
                                if let request = model.promptedPermissionRequest {
                                    PermissionRequestView(model: model, request: request)
                                }
                            }
                        }
                    } else {
                        SiteControlsButton(
                            model: model, size: CGSize(width: 28, height: 28),
                            showingSiteControls: $showingSiteControls, inToolbar: false)
                    }
                }
                .buttonStyle(CellButtonStyle(size: 28, cornerRadius: 9))
                .padding(.trailing, 4)
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.width
                } action: {
                    trailingWidth = $0
                }
                .opacity(controlsVisible ? 1 : 0)
                .allowsHitTesting(controlsVisible)
                .transition(.opacity.animation(AddressFieldLabel.swap))
            }
        }
        .onHover { hovering = $0 }
        .onChange(of: showingSiteControls || model.permissionPromptBinding(inPeekToolbar: false).wrappedValue) {
            layout.setHold(.popover, $1)
        }
    }
}

/// The host or the search prompt. Ody's own, by the author's decision, after open-arch: any change, a tab's or a
/// Space's, cross-fades in place, the new text sliding in from where the old one started.
struct AddressFieldLabel: View {
    static let swap = Animation.easeOut(duration: 0.1)

    /// How far the prompt's text sits right of the host's: the magnifier's 6 pt inset, 24 pt and 3 pt gap, less 12.
    private static let promptShift: CGFloat = 21

    let label: String?
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack(alignment: .leading) {
            if let label {
                Text(label)
                    .foregroundStyle(theme.addressText)
                    .padding(.leading, 12)
                    .id(label)
                    .transition(Self.swap(from: Self.promptShift))
            } else {
                HStack(spacing: 3) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(theme.promptGlyph)
                        .frame(width: 24, height: 24)
                        .padding(.leading, 6)
                    Text("Search or Enter URL…")
                }
                .transition(Self.swap(from: -Self.promptShift))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(Self.swap, value: label)
    }

    private static func swap(from offset: CGFloat) -> AnyTransition {
        .asymmetric(insertion: .opacity.combined(with: .offset(x: offset)), removal: .opacity)
    }
}

struct NavigationButtons: View {
    let model: WindowModel
    let page: (any Page)?
    let size: CGSize
    let spacing: CGFloat
    var showsReload = true
    var showsHover = false
    /// As Arc on a Developer Mode page: reload does what its menu's tick names, kept for the app under Arc's key, and
    /// a chevron beside it opens the menu.
    var developerReload = false
    @AppStorage("devModeReloadState") private var reloadState = "reload"

    var body: some View {
        let isLoading = page?.isLoading == true
        HStack(spacing: spacing) {
            button("arrow.left", 17, "Go back", "goBack", enabled: model.canGoBack(page)) { model.goBack(page) }
            button("arrow.right", 17, "Go forward", "goForward", enabled: page?.canGoForward ?? false) {
                page?.goForward()
            }
            if showsReload {
                HStack(spacing: 0) {
                    // Ody's own: while loading, the tooltip names the stop the button does.
                    button(
                        isLoading ? "xmark" : "arrow.clockwise", 16, "Reload this page", "reloadPage",
                        toolTip: isLoading ? ("Stop loading", "stopLoading") : nil, enabled: page != nil,
                        width: developerReload ? 19 : nil
                    ) {
                        if isLoading {
                            page?.stopLoading()
                        } else if developerReload, reloadState == "forceReload" {
                            page?.reloadBypassingCache()
                        } else {
                            page?.reload()
                        }
                    }
                    if developerReload {
                        PointerMenuButton(menu: reloadMenu) {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .medium))
                                .frame(width: 14, height: size.height)
                        }
                        .accessibilityLabel("Reload Options")
                        .disabled(page == nil)
                    }
                }
            }
        }
        .buttonStyle(ChromeButtonStyle(showsHover: showsHover))
    }

    private func reloadMenu() -> NSMenu {
        let menu = NSMenu()
        let modes = [
            ("Reload", "reload", "reloadPage", { page?.reload() }),
            ("Refresh (Ignore Cache)", "forceReload", "forceReloadPage", { page?.reloadBypassingCache() }),
        ]
        for (title, state, binding, reload) in modes {
            let item = MenuActionItem(title) {
                reloadState = state
                reload()
            }
            item.state = reloadState == state ? .on : .off
            let shortcut = model.keyBindings.state.shortcut(for: binding)
            item.keyEquivalent = shortcut?.menuKeyEquivalent ?? ""
            item.keyEquivalentModifierMask = shortcut?.modifiers ?? []
            menu.addItem(item)
        }
        menu.addItem(.separator())
        menu.addItem(MenuActionItem("Clear Cookies and Refresh") { page?.clearCookiesAndRefreshPage() })
        return menu
    }

    /// The tooltip goes outside `disabled`, which would stop its hover: Arc's greyed Back still shows its own.
    private func button(
        _ symbol: String, _ points: CGFloat, _ label: String, _ shortcut: String,
        toolTip: (title: String, shortcut: String)? = nil, enabled: Bool, width: CGFloat? = nil,
        action: @escaping () -> Void
    ) -> some View {
        let tip = toolTip ?? (label, shortcut)
        return Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: points))
                .frame(width: width ?? size.width, height: size.height)
        }
        .accessibilityLabel(label)
        .disabled(!enabled)
        .odyToolTip(
            showsHover
                ? OdyToolTipConfiguration(
                    title: tip.title, shortcut: model.keyBindings.state.shortcut(for: tip.shortcut))
                : nil)
    }
}

/// The theme's icon colours. With `showsHover`, as the author's recording of Arc's sidebar header shows: GrayA4 over
/// the whole button while it is enabled and under the pointer. The pressed fill is Ody's own.
struct ChromeButtonStyle: ButtonStyle {
    var showsHover = false

    func makeBody(configuration: Configuration) -> some View {
        Glyph(configuration: configuration, showsHover: showsHover)
    }

    private struct Glyph: View {
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.theme) private var theme
        @State private var hovering = false
        let configuration: Configuration
        let showsHover: Bool

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
            let lit = showsHover && isEnabled
            configuration.label
                .foregroundStyle(isEnabled ? theme.icon : theme.disabledIcon)
                .background {
                    if lit, configuration.isPressed {
                        shape.fill(theme.itemHoveredFill)
                    } else if lit, hovering {
                        shape.fill(theme.dockHoverFill)
                    }
                }
                .contentShape(Rectangle())
                .onHover { hovering = $0 }
        }
    }
}
