import ODK
import SwiftUI

extension WindowModel {
    func splitViewFocusColor(dark: Bool) -> Color {
        let palette = (space.map(features.spaces.theme(of:)) ?? .default).primaryColorPalette
        return (dark ? palette.shaded : palette.shadedDark).color
    }
}

struct ContentPanelTopBar: View {
    static let reloadMinimumWidth: CGFloat = 300

    let model: WindowModel
    let tabID: UUID
    let splitID: UUID?
    let isFocused: Bool
    let developer: Bool
    let width: CGFloat
    @State private var initialColor: NSColor?
    @State private var showingSiteControls = false
    @Environment(\.theme) private var windowTheme

    init(model: WindowModel, tabID: UUID, splitID: UUID?, isFocused: Bool, developer: Bool, width: CGFloat) {
        self.model = model
        self.tabID = tabID
        self.splitID = splitID
        self.developer = developer
        self.isFocused = isFocused
        self.width = width
        _initialColor = State(initialValue: model.pages[tabID].map(model.topBarColors.startingColor))
    }

    var body: some View {
        if developer, let page = model.pages[tabID] {
            DeveloperToolbar(model: model, tabID: tabID, page: page) { paneActions }
        } else {
            regularToolbar
        }
    }

    private var regularToolbar: some View {
        let page = model.pages[tabID]
        let color = page.flatMap { model.topBarColors.appliedColor(for: $0) } ?? initialColor
        let theme = color.map(Theme.init(toolbarOver:)) ?? windowTheme
        let showsReload = isFocused && width >= Self.reloadMinimumWidth
        let vertical = splitID.flatMap(model.state.splitView)?.layoutOrientation == .vertical
        return ZStack {
            HStack(spacing: 0) {
                NavigationButtons(
                    model: model, page: page, size: CGSize(width: 32, height: 24), spacing: 5,
                    showsReload: showsReload)
                Spacer()
                if isFocused {
                    SiteControlsButton(
                        model: model, size: CGSize(width: 32, height: 28),
                        showingSiteControls: $showingSiteControls,
                        hostsPermissionPrompt: false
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
                        model.copyURL(of: tabID)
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
                    model.select(tabID)
                    model.features.commandBar.open(.currentTab)
                } label: {
                    Text(model.addressLabel(of: tabID, whole: vertical) ?? "Search or Enter URL…")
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
                .onTapGesture { model.select(tabID) }
        }
        .overlay(alignment: .bottom) {
            (theme.isDark ? Color.white : .black).opacity(0.05).frame(height: 1).offset(y: 1)
        }
        .animation(.easeInOut(duration: 0.18), value: color)
    }

    @ViewBuilder private var paneActions: some View {
        let vertical = splitID.flatMap(model.state.splitView)?.layoutOrientation == .vertical
        if isFocused, let splitID { splitViewMenu(splitID, vertical: vertical) }
        Button {
            model.archivePinned(tabID)
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 13))
                .frame(width: 32, height: 24)
        }
        .buttonStyle(ChromeButtonStyle())
        .accessibilityLabel("Close Split View Pane")
    }

    private func splitViewMenu(_ splitID: UUID, vertical: Bool) -> some View {
        let tabIDs = model.state.presentedTabIDs(with: tabID)
        let index = tabIDs.firstIndex(of: tabID) ?? 0
        return Menu {
            Button(vertical ? "Move Up" : "Move Left", systemImage: vertical ? "arrow.up.square" : "arrow.left.square")
            { model.moveSplitViewPane(tabID, by: -1) }
            .disabled(tabIDs.first == tabID)
            Button(
                vertical ? "Move Down" : "Move Right",
                systemImage: vertical ? "arrow.down.square" : "arrow.right.square"
            ) { model.moveSplitViewPane(tabID, by: 1) }
            .disabled(tabIDs.last == tabID)
            Divider()
            Button(
                vertical ? "Add Top Split" : "Add Right Split",
                systemImage: vertical ? "rectangle.tophalf.inset.filled" : "rectangle.righthalf.inset.filled"
            ) { model.addSplitViewPane(at: vertical ? index : index + 1) }
            .disabled(!model.canAddSplitViewPane)
            Button(
                vertical ? "Add Bottom Split" : "Add Left Split",
                systemImage: vertical ? "rectangle.bottomhalf.inset.filled" : "rectangle.lefthalf.inset.filled"
            ) { model.addSplitViewPane(at: vertical ? index + 1 : index) }
            .disabled(!model.canAddSplitViewPane)
            Divider()
            Button("Separate Tab from Split", systemImage: "rectangle.portrait.and.arrow.right") {
                model.separateFromSplitView(tabID)
            }
            Button(
                vertical ? "Convert to Horizontal Split View" : "Convert to Vertical Split View",
                systemImage: vertical ? "square.split.2x1" : "square.split.1x2"
            ) { model.flipSplitViewLayoutOrientation(splitID) }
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

struct SplitViewContentPlaceholderView: View {
    let model: WindowModel
    @Environment(\.windowColorScheme) private var colorScheme
    @Environment(\.theme) private var theme

    var body: some View {
        let dark = colorScheme == .dark
        VStack(spacing: 0) {
            ZStack {
                HStack(spacing: 0) {
                    NavigationButtons(
                        model: model, page: nil, size: CGSize(width: 32, height: 24), spacing: 5,
                        showsReload: false)
                    Spacer()
                    Button {
                        model.features.commandBar.close()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13))
                            .frame(width: 32, height: 24)
                    }
                    .buttonStyle(ChromeButtonStyle())
                    .accessibilityLabel("Close Split View Pane")
                }
                .padding(.horizontal, 5)
                Text("Search or Enter URL…")
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .foregroundStyle(theme.addressText)
                    .padding(.horizontal, 79)
            }
            .frame(height: 32)
            (dark ? Color.white : .black).opacity(0.05).frame(height: 1)
            Color.clear
        }
        .background(Color.white.opacity(dark ? 0.1 : 0.666))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
