import ODK
import OdyApplication
import OdyUpdates
import SwiftUI
import UniformTypeIdentifiers

struct SidebarView: View {
    let features: WindowFeatures
    let sidebar: WindowSidebar
    let chrome: any SidebarRowChrome
    let library: LibraryViewModel
    let layout: WindowLayoutController
    let address: SidebarAddress
    @State private var overLibraryButton = false
    @State private var overFlyout = false
    @State private var showingFlyout = false
    @State private var flyoutHeight: CGFloat = 0
    @State private var bannerHeight: CGFloat = 0
    @State private var pointerInside = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let recent = showingFlyout ? library.flyoutEntries : []
        let flyoutVisible = !recent.isEmpty
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                SidebarHeader(features: features, layout: layout, address: address)
                SidebarPagingContainerView(
                    features: features, sidebar: sidebar, chrome: chrome, layout: layout, showsDownloads: flyoutVisible)
            }
            .mask(alignment: .bottom) {
                VStack(spacing: 0) {
                    Color.black
                    LinearGradient(
                        colors: [.black, flyoutVisible ? .clear : .black], startPoint: .top, endPoint: .bottom
                    )
                    .frame(height: 112)
                    (flyoutVisible ? Color.clear : Color.black)
                        .frame(height: max(0, flyoutHeight - 6))
                }
            }
            .overlay(alignment: .bottom) {
                if flyoutVisible {
                    DownloadsFlyout(library: library, entries: recent)
                        .sidebarMenuExclusion(includingItemMenus: true)
                        .onGeometryChange(for: CGFloat.self) {
                            $0.size.height
                        } action: {
                            flyoutHeight = $0
                        }
                        .onHover { overFlyout = $0 }
                        .onDisappear { overFlyout = false }
                        .offset(y: 6)
                        .transition(reduceMotion ? .opacity : .offset(y: 12).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: flyoutVisible)
            let showsBanner = features.updates.sidebarBanner != nil
            if showsBanner { Color.clear.frame(height: bannerHeight) }
            VStack(spacing: 0) {
                MediaControlsView(
                    media: features.media, isPrivate: features.spacePages.kind == .incognito,
                    theme: features.chrome.theme)
                spaces
            }
            .overlay(alignment: .top) {
                if showsBanner {
                    Color.clear.frame(height: 0)
                        .overlay(alignment: .bottom) {
                            SidebarBannerView(softwareUpdate: features.updates) {
                                features.navigation.host?.open(SoftwareUpdate.releasesURL)
                            }
                            .padding(.horizontal, 6)
                            .padding(.bottom, 6)
                            .onPreferenceChange(SidebarBannerHeight.self) { bannerHeight = $0 + 6 }
                        }
                }
            }
        }
        .overlay(alignment: .trailing) {
            EdgeFeedbackView(progress: layout.spaceCreationPull.progress, reveal: layout.spaceCreationPull.reveal)
        }
        .task(id: overLibraryButton || overFlyout) {
            if overLibraryButton || overFlyout {
                showingFlyout = true
            } else if showingFlyout {
                try? await Task.sleep(for: .milliseconds(300))
                if !Task.isCancelled { showingFlyout = false }
            }
        }
        .onChange(of: !features.spacePages.showsLibrary) {
            overLibraryButton = false
            overFlyout = false
            showingFlyout = false
            pointerInside = false
        }
        .frame(width: layout.sidebarWidth, alignment: .leading)
        .onHover { pointerInside = $0 }
        .environment(\.sidebarRevealsControls, pointerInside || layout.sidebarPresentation == .floating)
        .animation(.easeInOut(duration: 0.19), value: pointerInside)
    }

    private var spaces: some View {
        let creation = layout.dockSpaceCreationProgress
        let fade = (1 - creation) * (features.spaces.creation == nil ? 1 : 0.86)
        return HStack(spacing: 2) {
            LibraryButton(
                library: library, shortcut: features.chrome.shortcut(for: "viewLibrary")
            )
            .modifier(DockHoverFill())
            .onHover { overLibraryButton = $0 }
            .opacity(fade)
            .allowsHitTesting(creation == 0)
            if features.spacePages.kind == .main {
                SidebarDock(features: features, layout: layout)
            } else {
                Spacer(minLength: 0)
            }
            SidebarPlusButton(features: features, layout: layout)
                .modifier(DockHoverFill())
                .opacity(fade)
                .allowsHitTesting(creation == 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
    }
}

struct DockHoverFill: ViewModifier {
    @State private var hovered = false
    @Environment(\.theme) private var theme

    func body(content: Self.Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(theme.dockHoverFill)
                    .opacity(hovered ? 1 : 0)
            }
            .onHover { hovered = $0 }
            .animation(.easeInOut(duration: 0.25), value: hovered)
    }
}

extension EnvironmentValues {
    @Entry var sidebarRevealsControls = false
}
