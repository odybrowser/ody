import ODK
import OdyCapture
import OdyDomain
import OdyIdentity
import OdyProfiles
import SwiftUI

struct DeveloperToolbar<Trailing: View>: View {
    let features: WindowFeatures
    let content: ContentID
    let page: any Page
    var showSidebar: (() -> Void)?
    var inPane = false
    @ViewBuilder let trailing: Trailing
    @State private var showingSiteControls = false
    @State private var showingExtensions = false
    @Environment(\.windowColorScheme) private var scheme
    @AppStorage(PageToolbar.key) private var ordinaryToolbarShown = false

    var body: some View {
        let palette = features.chrome.theme.semanticColorPalette[scheme]
        let fill = scheme == .dark ? palette.focus.over(.black) : palette.maxContrastColor.opacity(0.02).over(.white)
        let chrome = Theme(toolbarOver: fill.nsColor)
        let accent = palette.maxContrastColor.color
        HStack(spacing: 2) {
            if let showSidebar {
                tool("Show Sidebar", "sidebar.left", action: showSidebar)
                    .labelStyle(.iconOnly)
            }
            tool("Site Settings", page.securityLevel == .secure ? "lock.fill" : "info.circle") {
                showingSiteControls = true
            }
            .labelStyle(.iconOnly)
            .onChange(of: page.url?.host()) { showingSiteControls = false }
            .onChange(of: features.chrome.frontPage?.id) {
                if features.chrome.frontPage?.id != page.id { showingSiteControls = false }
            }
            .modifier(
                ExtensionPickerHost(
                    extensions: features.extensions, showingSiteControls: $showingSiteControls,
                    isFront: page.id == features.chrome.frontPage?.id)
            )
            .popover(isPresented: $showingSiteControls, arrowEdge: .bottom) {
                SiteControlsView(
                    features: features, page: page, isSecure: page.securityLevel == .secure,
                    isInternal: page.url?.scheme == "chrome"
                ) {
                    showingSiteControls = false
                }
            }
            .background {
                let isFront = page.id == features.chrome.frontPage?.id
                if ordinaryToolbarShown && isFront {
                    Color.clear.modifier(PermissionPromptPopover(features: features, inPeekToolbar: false))
                }
                if (ordinaryToolbarShown || inPane) && isFront {
                    Color.clear.modifier(ReloadNudgePopover(features: features))
                }
            }
            Button {
                features.chrome.select(content)
                features.commandBar.open(.currentTab)
            } label: {
                Text(page.url?.absoluteString ?? "")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(chrome.foreground)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(minWidth: 44, maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Edit URL")
            .accessibilityValue(page.url?.absoluteString ?? "")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 2) {
                    tool("Copy Link", "link") { features.chrome.copyAddress(of: content) }
                    divider
                    PortraitCaptureButton(capture: features.capture, page: page, tabID: content.rawValue)
                    Button {
                        features.chrome.select(content)
                        features.capture.startRegion(on: page)
                    } label: {
                        Image(systemName: "camera").frame(width: 28, height: 28).contentShape(Rectangle())
                    }
                    .accessibilityLabel("Capture a portion of this page")
                    .odyToolTip(
                        "Capture a portion of this page", shortcut: features.chrome.shortcut(for: "capturePage")
                    )
                    .environment(\.odyToolTipPalette, .developerToolbar(palette))
                    divider
                    inspectorActions
                    divider
                }
                .fixedSize()
                .labelStyle(.iconOnly)
                Menu {
                    tool("Copy Link", "link") { features.chrome.copyAddress(of: content) }
                    Divider()
                    tool("Capture in Portrait Mode", "camera.macro") {
                        features.capture.perform(.portrait, on: page)
                    }
                    tool("Capture a portion of this page", "camera") { features.capture.startRegion(on: page) }
                    Divider()
                    inspectorActions
                } label: {
                    Image(systemName: "ellipsis").frame(width: 28, height: 28)
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .accessibilityLabel("Developer Tools")
            }
            tool("Extensions Menu", "puzzlepiece.extension") { showingExtensions = true }
                .labelStyle(.iconOnly)
                .popover(isPresented: $showingExtensions, arrowEdge: .bottom) {
                    DeveloperExtensionsPopover(
                        extensions: features.extensions,
                        profileName: features.profiles.name(of: ProfileID(page.profileID)), palette: palette
                    ) {
                        showingExtensions = false
                    }
                }
            pinnedExtensions
                .environment(\.theme, chrome)
                .environment(\.odyToolTipPalette, .developerToolbar(palette))
            trailing.environment(\.theme, chrome)
        }
        .task(id: page.id) { features.extensions.developerModeEntered(on: content) }
        .buttonStyle(.plain)
        .foregroundStyle(accent)
        .padding(.horizontal, 5)
        .frame(height: 40)
        .background {
            Canvas { context, size in
                var stripes = Path()
                for x in stride(from: -size.height, through: size.width + 12, by: 45) {
                    stripes.move(to: CGPoint(x: x, y: 0))
                    stripes.addLine(to: CGPoint(x: x + size.height, y: size.height))
                }
                context.stroke(stripes, with: .color(accent.opacity(scheme == .dark ? 0.02 : 0.015)), lineWidth: 15)
            }
            .background(fill.color)
        }
    }

    @ViewBuilder private var pinnedExtensions: some View {
        let pinned = features.extensions.pinnedActions(for: ProfileID(page.profileID))
        let slot: CGFloat = 28
        if !pinned.isEmpty {
            GeometryReader { geometry in
                let capacity = max(0, Int(geometry.size.width / slot))
                HStack(spacing: 0) {
                    ForEach(pinned.suffix(capacity)) { action in
                        PinnedExtensionButton(
                            extensions: features.extensions, action: action, size: CGSize(width: slot, height: slot)
                        ) {
                            if features.chrome.selectedPage?.id != page.id {
                                features.chrome.select(content)
                                page.activate()
                            }
                        }
                        .modifier(ToolbarExtensionHover())
                    }
                }
            }
            .frame(maxWidth: CGFloat(pinned.count) * slot)
            .frame(height: slot)
        }
    }

    private var divider: some View {
        Rectangle().fill(.foreground.opacity(0.15)).frame(width: 1, height: 20).padding(.horizontal, 2)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var inspectorActions: some View {
        tool("Toggle Console", "terminal") { page.devTools.toggleConsole() }
        tool("Toggle Network Panel", "network") { page.devTools.toggleNetwork() }
        tool("Inspect Element", "scope") { page.devTools.inspect() }
    }

    private func tool(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            features.chrome.select(content)
            action()
        } label: {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol)
                    .font(.system(size: 14))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
        }
        .accessibilityLabel(title)
        .odyToolTip(title)
    }
}
