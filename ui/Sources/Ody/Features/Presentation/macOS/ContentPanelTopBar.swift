import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

struct ContentPanelTopBar: View {
    static let reloadMinimumWidth: CGFloat = 300

    let features: WindowFeatures
    let content: ContentID
    let split: TabID?
    let isFocused: Bool
    let developer: Bool
    let width: CGFloat
    @State private var initialColor: NSColor?
    @State private var showingSiteControls = false
    @Environment(\.theme) private var windowTheme
    @AppStorage(PageToolbar.key) private var windowToolbarShown = false

    init(
        features: WindowFeatures, content: ContentID, split: TabID?, isFocused: Bool, developer: Bool, width: CGFloat
    ) {
        self.features = features
        self.content = content
        self.split = split
        self.developer = developer
        self.isFocused = isFocused
        self.width = width
        _initialColor = State(
            initialValue: features.chrome.page(of: content).map(features.chrome.barColors.startingColor))
    }

    var body: some View {
        if developer, let page = features.chrome.page(of: content) {
            DeveloperToolbar(features: features, content: content, page: page, inPane: true) { paneActions }
        } else {
            regularToolbar
        }
    }

    private var regularToolbar: some View {
        let chrome = features.chrome
        let page = chrome.page(of: content)
        let color = page.flatMap { chrome.barColors.appliedColor(for: $0) } ?? initialColor
        let theme = color.map(Theme.init(toolbarOver:)) ?? windowTheme
        let showsReload = isFocused && width >= Self.reloadMinimumWidth
        let vertical = split.flatMap(features.panes.orientation) == .vertical
        return ZStack {
            HStack(spacing: 0) {
                NavigationButtons(
                    navigation: features.navigation, keyBindings: chrome.keyBindings, page: page,
                    size: CGSize(width: 32, height: 24), spacing: 5, showsReload: showsReload)
                Spacer()
                if isFocused {
                    SiteControlsButton(
                        features: features, size: CGSize(width: 32, height: 28),
                        showingSiteControls: $showingSiteControls,
                        hostsPermissionPrompt: windowToolbarShown
                    )
                    .buttonStyle(ChromeButtonStyle())
                    .frame(width: showsReload ? 32 : 0)
                    .opacity(showsReload ? 1 : 0)
                    .allowsHitTesting(showsReload)
                    .accessibilityHidden(!showsReload)
                }
                paneActions
            }
            .padding(.horizontal, 5)
            HStack(spacing: 3) {
                if width >= Self.reloadMinimumWidth, page?.url != nil {
                    Button {
                        chrome.copyAddress(of: content)
                    } label: {
                        Image(systemName: "link")
                            .font(.system(size: 13))
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(ChromeButtonStyle())
                    .accessibilityLabel("Copy Current URL")
                }
                if let level = page?.securityLevel, level == .warning || level == .dangerous {
                    Image(systemName: "lock.slash.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.red)
                        .frame(width: 24, height: 24)
                        .accessibilityLabel("Site is not secure")
                }
                Button {
                    chrome.select(content)
                    features.commandBar.open(.currentTab)
                } label: {
                    Text(chrome.addressLabel(of: content, whole: vertical) ?? "Search or Enter URL…")
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.head)
                        .foregroundStyle(page?.url == nil ? theme.secondaryText : theme.addressText)
                        .frame(height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, showsReload ? 116 : 79)
        }
        .frame(height: 32)
        .environment(\.theme, theme)
        .background {
            (color.map { Color(nsColor: $0) } ?? .clear)
                .contentShape(Rectangle())
                .onTapGesture { chrome.select(content) }
        }
        .overlay(alignment: .bottom) {
            (theme.isDark ? Color.white : .black).opacity(0.05).frame(height: 1).offset(y: 1)
        }
        .animation(.easeInOut(duration: 0.18), value: color)
    }

    @ViewBuilder private var paneActions: some View {
        let vertical = split.flatMap(features.panes.orientation) == .vertical
        if isFocused, let split { splitViewMenu(split, vertical: vertical) }
        Button {
            features.panes.close(content)
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 13))
                .frame(width: 32, height: 24)
        }
        .buttonStyle(ChromeButtonStyle())
        .accessibilityLabel("Close Split View Pane")
    }

    private func splitViewMenu(_ split: TabID, vertical: Bool) -> some View {
        let panes = features.panes
        let order = panes.panes(beside: content)
        let index = order.firstIndex(of: content) ?? 0
        return Menu {
            Button(vertical ? "Move Up" : "Move Left", systemImage: vertical ? "arrow.up.square" : "arrow.left.square")
            { panes.move(content, by: -1) }
            .disabled(order.first == content)
            Button(
                vertical ? "Move Down" : "Move Right",
                systemImage: vertical ? "arrow.down.square" : "arrow.right.square"
            ) { panes.move(content, by: 1) }
            .disabled(order.last == content)
            Divider()
            Button(
                vertical ? "Add Top Split" : "Add Right Split",
                systemImage: vertical ? "rectangle.tophalf.inset.filled" : "rectangle.righthalf.inset.filled"
            ) { panes.add(at: vertical ? index : index + 1, orientation: .horizontal) }
            .disabled(!panes.canAdd)
            Button(
                vertical ? "Add Bottom Split" : "Add Left Split",
                systemImage: vertical ? "rectangle.bottomhalf.inset.filled" : "rectangle.lefthalf.inset.filled"
            ) { panes.add(at: vertical ? index + 1 : index, orientation: .horizontal) }
            .disabled(!panes.canAdd)
            Divider()
            Button("Separate Tab from Split", systemImage: "rectangle.portrait.and.arrow.right") {
                panes.separate(content)
            }
            Button(
                vertical ? "Convert to Horizontal Split View" : "Convert to Vertical Split View",
                systemImage: vertical ? "square.split.2x1" : "square.split.1x2"
            ) { panes.flip(split) }
            Divider()
            Button("Share Split View…", systemImage: "square.and.arrow.up") {}.disabled(true)
        } label: {
            Image(systemName: "square.split.2x1")
                .font(.system(size: 14))
                .frame(width: 32, height: 24)
        }
        .menuStyle(.button)
        .buttonStyle(ChromeButtonStyle())
        .menuIndicator(.hidden)
        .labelStyle(.titleAndIcon)
        .accessibilityLabel("Split View Menu")
        .fixedSize()
    }
}
