import AppKit
import ODK
import OdyApplication
import SwiftUI

struct PageToolbar: View {
    static let key = "topBarURLEnabled"
    static var isShown: Bool {
        get { UserDefaults.standard.bool(forKey: key) }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    let features: WindowFeatures
    let showSidebar: (() -> Void)?
    @State private var showingSiteControls = false
    @State private var initialColor: NSColor?
    @State private var toolbarWidth: CGFloat = 0
    @State private var naturalURLWidth: CGFloat = 0
    @Environment(\.theme) private var windowTheme

    init(features: WindowFeatures, showSidebar: (() -> Void)?) {
        self.features = features
        self.showSidebar = showSidebar
        _initialColor = State(
            initialValue: features.chrome.selectedPage.map(features.chrome.barColors.startingColor))
    }

    var body: some View {
        let chrome = features.chrome
        let color = chrome.selectedPage.flatMap { chrome.barColors.appliedColor(for: $0) } ?? initialColor
        let theme = color.map(Theme.init(toolbarOver:)) ?? windowTheme
        let showsSidebarButton = showSidebar != nil
        let navigationSize = CGSize(width: 32, height: 24)
        let navigationSpacing: CGFloat = 5
        let leadingWidth: CGFloat =
            5 + (showsSidebarButton ? navigationSize.width + navigationSpacing : 0) + navigationSize.width * 3
            + navigationSpacing * 2
        let trailingFixed: CGFloat = 5 + 32 + 4 + 32
        let pinned = features.extensions.pinnedActions
        let maxCenter = max(150, toolbarWidth - 2 * leadingWidth - 16)
        let shownCenter = min(max(naturalURLWidth, 150), maxCenter)
        let rightRoom = max(0, (toolbarWidth - shownCenter) / 2 - trailingFixed - 8)
        let maxExtensions = toolbarWidth > 0 ? Int(floor(rightRoom / 36)) : pinned.count
        let shownExtensions = Array(pinned.suffix(max(0, maxExtensions)))
        let extensionsWidth = CGFloat(shownExtensions.count) * 36
        let centerPadding = max(leadingWidth + 12, trailingFixed + extensionsWidth + 12)
        VStack(spacing: 0) {
            ZStack {
                HStack(spacing: 0) {
                    if let showSidebar {
                        Button(action: showSidebar) {
                            Image(systemName: "sidebar.left")
                                .font(.system(size: 16))
                                .frame(width: navigationSize.width, height: navigationSize.height)
                        }
                        .buttonStyle(ChromeButtonStyle())
                        .odyToolTip("Show Sidebar")
                        .accessibilityLabel("Show Sidebar")
                        .padding(.trailing, navigationSpacing)
                    }
                    NavigationButtons(
                        navigation: features.navigation, keyBindings: chrome.keyBindings, page: chrome.selectedPage,
                        size: navigationSize, spacing: navigationSpacing)
                    Spacer()
                    if !shownExtensions.isEmpty {
                        HStack(spacing: 4) {
                            ForEach(shownExtensions) { action in
                                PinnedExtensionButton(
                                    extensions: features.extensions, action: action,
                                    size: CGSize(width: 32, height: 28)
                                )
                                .modifier(ToolbarExtensionHover())
                            }
                        }
                        .padding(.trailing, 4)
                    }
                    SiteControlsButton(
                        features: features, size: CGSize(width: 32, height: 28),
                        showingSiteControls: $showingSiteControls
                    )
                    .buttonStyle(ChromeButtonStyle())
                    SplitViewMenuButton(panes: features.panes)
                        .padding(.leading, 4)
                }
                .padding(.leading, 5)
                .padding(.trailing, 5)
                HStack(spacing: 3) {
                    CopyLinkButton(navigation: features.navigation, size: 24)
                        .buttonStyle(ChromeButtonStyle())
                        .opacity(chrome.address == nil ? 0 : 1)
                    Button {
                        features.commandBar.open(.currentTab)
                    } label: {
                        ToolbarAddressLabel(url: chrome.address, placeholder: "Search or Enter URL…")
                            .frame(height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Color.clear.frame(width: 24)
                }
                .padding(.horizontal, centerPadding)
            }
            .frame(height: 32)
            .onGeometryChange(for: CGFloat.self) {
                $0.size.width
            } action: {
                toolbarWidth = $0
            }
            .background {
                HStack(spacing: 3) {
                    Color.clear.frame(width: 24)
                    ToolbarAddressLabel(url: chrome.address, placeholder: "Search or Enter URL…")
                    Color.clear.frame(width: 24)
                }
                .fixedSize()
                .hidden()
                .onGeometryChange(for: CGFloat.self) {
                    $0.size.width
                } action: {
                    naturalURLWidth = $0
                }
            }
            (theme.isDark ? Color.white : .black).opacity(0.05).frame(height: 1)
        }
        .environment(\.theme, theme)
        .background(color.map { Color(nsColor: $0) } ?? .clear)
        .animation(.easeInOut(duration: 0.18), value: color)
        .background(WindowDragRegion())
    }
}
