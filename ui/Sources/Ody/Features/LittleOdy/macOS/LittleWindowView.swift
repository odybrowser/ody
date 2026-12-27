import ODK
import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

struct LittleWindowView: View {
    let features: WindowFeatures
    let host: any LittleWindowHost
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let theme = WindowTheme.default
        let background = theme.background[colorScheme]
        let appearance = background.contentOverBackgroundAppearance
        let focus = theme.semanticColorPalette[colorScheme].focus.color
        Group {
            if host.isPresented {
                VStack(spacing: 0) {
                    LittleBrowserToolbar(features: features, host: host)
                        .environment(\.colorScheme, appearance.colorScheme)
                    content(palette: theme.semanticColorPalette[appearance.colorScheme])
                }
                .background { WindowSurface(background: background, next: nil) }
                .windowToast(of: features.toasts)
                .overlay {
                    if let bar = features.commandBar.bar {
                        CommandBarView(
                            controller: features.commandBar, surroundings: host.surroundings,
                            bar: bar, themeFocus: focus, presentation: .littleWindow
                        )
                        .id(ObjectIdentifier(bar))
                    }
                }
            } else if let bar = features.commandBar.bar {
                CommandBarView(
                    controller: features.commandBar, surroundings: host.surroundings, bar: bar,
                    themeFocus: focus, presentation: .littleBar
                )
                .id(ObjectIdentifier(bar))
            }
        }
        .overlay {
            if let dialog = features.shownDialog {
                DialogView(requests: features.requests, dialog: dialog).id(ObjectIdentifier(dialog))
            }
        }
        .overlay {
            if let request = features.shownExtensionRequest {
                ExtensionRequestView(requests: features.requests, request: request).id(ObjectIdentifier(request))
            }
        }
        .onChange(of: features.chrome.selectedPage?.id) { _, _ in
            DispatchQueue.main.async {
                features.focus.request(.selection)
            }
        }
        .onChange(of: features.shownDialog == nil && features.shownExtensionRequest == nil) { _, none in
            if none { features.focus.request(.overlayDismissed) }
        }
        .environment(
            \.theme, Theme(palette: theme.semanticColorPalette[appearance.colorScheme], appearance: appearance)
        )
        .environment(\.windowColorScheme, colorScheme)
        .environment(\.pageHosts, host.pageHosts)
        .ignoresSafeArea()
    }

    private func content(palette: WindowTheme.SemanticColorPalette) -> some View {
        Group {
            if let page = features.chrome.selectedPage {
                PageContentView(
                    page: page, treatment: .little,
                    attached: { features.focus.request(.hostAttached, page: PageID(page.id)) }
                )
                .pageRootBackground(page)
            } else {
                Color.clear
            }
        }
        .overlay(alignment: .bottom) {
            LittleBrowserDownloadsTray(host: host).environment(\.colorScheme, colorScheme)
        }
        .findInPage(features.find, on: features.chrome.selectedPage, hasTopBar: false)
        .toast(of: features.toasts, on: features.chrome.selectedPage)
        .overlay(alignment: .topLeading) {
            if let request = features.waitingPermissionRequest {
                LittlePermissionRequestView(prompt: features.permissionPrompt, request: request, palette: palette)
                    .id(ObjectIdentifier(request))
                    .padding(8)
                    .transition(.scale(scale: 0.8, anchor: .leading).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.1), value: features.waitingPermissionRequest == nil)
        .overlay(alignment: .topTrailing) {
            if features.little.showsTip {
                let scaleFade = AnyTransition.scale(scale: 0.8, anchor: .trailing).combined(with: .opacity)
                LittleBrowserTip { features.little.dismissTip() }
                    .padding(8)
                    .transition(
                        .asymmetric(
                            insertion: host.opensFromMenu ? .identity : scaleFade,
                            removal: scaleFade))
            }
        }
        .animation(.easeInOut(duration: 0.1), value: features.little.showsTip)
        .overlay(alignment: .top) {
            LoadingIndicator(isLoading: features.chrome.selectedPage?.isLoading == true)
        }
    }
}
