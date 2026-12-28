import AppKit
import ODK
import OdyApplication
import SwiftUI

struct SiteControlsButton: View {
    let features: WindowFeatures
    let size: CGSize
    @Binding var showingSiteControls: Bool
    var hostsPermissionPrompt = true
    var inToolbar = true

    var body: some View {
        let page = features.chrome.frontPage
        Button {
            showingSiteControls = true
        } label: {
            Image(systemName: "slider.horizontal.2.square")
                .font(.system(size: 16))
                .frame(width: size.width, height: size.height)
        }
        .accessibilityLabel("Site Control Center")
        .disabled(!features.siteSettings.isAvailable)
        .modifier(
            ExtensionPickerHost(
                extensions: features.extensions, showingSiteControls: $showingSiteControls, inToolbar: inToolbar)
        )
        .onChange(of: [page?.id.uuidString, page?.url?.host()]) { showingSiteControls = false }
        .popover(isPresented: $showingSiteControls, arrowEdge: .bottom) {
            SiteControlsView(
                features: features, page: page, isSecure: page?.securityLevel == .secure,
                isInternal: page?.url?.scheme == "chrome"
            ) {
                showingSiteControls = false
            }
        }
        .background {
            if hostsPermissionPrompt {
                Color.clear.modifier(PermissionPromptPopover(features: features, inPeekToolbar: false))
                Color.clear.modifier(ReloadNudgePopover(features: features))
            }
        }
    }
}

struct CopyLinkButton: View {
    let navigation: NavigationController
    let size: CGFloat

    var body: some View {
        Button {
            navigation.perform(.copyURL)
        } label: {
            Image(systemName: "link")
                .font(.system(size: 13))
                .frame(width: size, height: size)
        }
        .accessibilityLabel("Copy Current URL")
    }
}
