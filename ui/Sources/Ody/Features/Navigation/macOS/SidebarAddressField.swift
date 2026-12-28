import ODK
import OdyApplication
import SwiftUI

struct SidebarAddress: Equatable {
    var label: String?
    var awaitsPane = false
    var inSplit = false
    var hasFavorites = false
    var isPrivate = false
}

struct SidebarAddressField: View {
    static let height: CGFloat = 36

    let features: WindowFeatures
    let layout: WindowLayoutController
    let address: SidebarAddress
    @State private var showingSiteControls = false
    @State private var hovering = false
    @State private var trailingWidth: CGFloat = 0
    @State private var frame = CGRect.zero
    @Environment(\.theme) private var theme
    @Environment(\.sidebarRevealsControls) private var revealed

    var body: some View {
        let field = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let hasPage = features.chrome.address != nil && !address.awaitsPane
        let prompts = features.permissionPromptShown(inPeekToolbar: false).wrappedValue
        let nudges = !address.inSplit && features.reloadNudge.name != nil
        let blocked = features.chrome.frontPage?.blockedPopups.isEmpty == false
        let controlsVisible = hasPage && (revealed || showingSiteControls || prompts || nudges || blocked)
        let pinned =
            hasPage
            ? PinnedExtensionLayout.addressFieldActions(
                features.extensions.pinnedActions, sidebarWidth: layout.sidebarWidth,
                hasFavorites: address.hasFavorites, staticButtons: 2)
            : []
        Button {
            features.commandBar.open(address.awaitsPane ? .newTab : .currentTab, over: frame)
        } label: {
            AddressFieldLabel(label: address.awaitsPane ? nil : address.label)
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
                    field.fill(hovering || address.isPrivate ? theme.itemHoveredFill : theme.itemFill)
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
                            extensions: features.extensions, action: action, size: CGSize(width: 28, height: 28))
                    }
                    CopyLinkButton(navigation: features.navigation, size: 28)
                    if address.inSplit {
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
                            Color.clear.modifier(PermissionPromptPopover(features: features, inPeekToolbar: false))
                        }
                    } else {
                        SiteControlsButton(
                            features: features, size: CGSize(width: 28, height: 28),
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
        .onChange(of: showingSiteControls || prompts || nudges) {
            layout.setHold(.popover, $1)
        }
    }
}
