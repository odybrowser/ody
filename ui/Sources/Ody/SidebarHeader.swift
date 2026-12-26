import ODK
import SwiftUI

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
            let shift = layout.addressFieldShift
            if !showsToolbar, model.features.spaces.creation == nil || shift != nil {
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
                model.features.extensions.pinnedActions, sidebarWidth: layout.sidebarWidth,
                hasFavorites: model.sidebarContext == .global && !model.favorites.isEmpty, staticButtons: 2)
            : []
        Button {
            model.features.commandBar.open(model.emptySplitViewPaneIndex == nil ? .currentTab : .newTab, over: frame)
        } label: {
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
                HStack(spacing: 0) {
                    ForEach(pinned) { action in
                        PinnedExtensionButton(
                            model: model, action: action, size: CGSize(width: 28, height: 28))
                    }
                    CopyLinkButton(model: model, size: 28)
                    if model.presentedTabIDs.count > 1 {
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

struct AddressFieldLabel: View {
    static let swap = Animation.easeOut(duration: 0.1)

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
