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
        let blocked = page?.blockedPopups.count ?? 0
        Button {
            showingSiteControls = true
        } label: {
            Image(systemName: "slider.horizontal.2.square")
                .font(.system(size: 16))
                .frame(width: size.width, height: size.height)
                .overlay(alignment: .topTrailing) {
                    if blocked > 0 {
                        Circle().fill(.orange).frame(width: 7, height: 7).offset(x: -3, y: 3)
                    }
                }
        }
        .accessibilityLabel("Site Control Center")
        .accessibilityValue(blocked == 0 ? "" : blocked == 1 ? "1 pop-up blocked" : "\(blocked) pop-ups blocked")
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
            }
            Color.clear.modifier(ReloadNudgePopover(features: features))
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
