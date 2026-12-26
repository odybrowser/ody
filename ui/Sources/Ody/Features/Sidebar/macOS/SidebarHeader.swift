import ODK
import OdyApplication
import SwiftUI

struct SidebarHeader: View {
    let features: WindowFeatures
    let layout: WindowLayoutController
    let address: SidebarAddress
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
                .odyToolTip(sidebarToggleLabel, shortcut: features.chrome.shortcut(for: "showSidebar"))
                Spacer(minLength: 0)
                let developer = features.developer.host?.isDeveloperModeOn ?? false
                if !showsToolbar || developer, layout.sidebarWidth >= 215 {
                    NavigationButtons(
                        navigation: features.navigation, keyBindings: features.chrome.keyBindings,
                        page: features.chrome.frontPage, size: CGSize(width: 32, height: 32), spacing: 2,
                        showsHover: true, developerReload: developer)
                }
            }
            .padding(.leading, 77)
            .padding(.trailing, 6)
            .padding(.top, 7.5)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: showsToolbar ? 36 : 46, alignment: .top)
            .background(WindowDragRegion(onDragStart: layout.holdFloatingSidebarForWindowDrag))
            let shift = layout.addressFieldShift
            if !showsToolbar, features.spaces.creation == nil || shift != nil {
                let fade = layout.spaceCreationFade
                SidebarAddressField(features: features, layout: layout, address: address)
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
