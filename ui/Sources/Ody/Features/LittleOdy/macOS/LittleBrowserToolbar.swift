import ODK
import OdyApplication
import OdyDomain
import OdyProfiles
import SwiftUI

struct LittleBrowserToolbar: View {
    let features: WindowFeatures
    let host: any LittleWindowHost
    @State private var hoveredSegment: Segment?
    @Environment(\.theme) private var theme

    private enum Segment { case move, menu }

    private func ink(_ light: Double, _ dark: Double) -> Color {
        theme.isDark ? .white.opacity(dark) : .black.opacity(light)
    }

    var body: some View {
        let target = features.chrome.selectedPage.map(PageNavigationTarget.init)
        let canGoBack = features.navigation.canGoBack(target)
        HStack(spacing: 0) {
            WindowStandardButtonsView(zoomAction: { features.little.openInDestination() })
                .padding(.leading, 10)
            if canGoBack {
                Button {
                    features.navigation.goBack(target)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(ink(0.3, 0.3))
                        .frame(width: 29.5, height: 31)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
                .padding(.leading, 9.5)
            }
            field
                .padding(.leading, canGoBack ? 4 : 13.5)
            moveButton
                .fixedSize()
                .layoutPriority(1)
                .padding(.leading, 8.5)
                .padding(.trailing, 7.5)
                .offset(y: -0.5)
        }
        .frame(height: 47)
        .background(WindowDragRegion())
    }

    private var field: some View {
        HStack(spacing: 0) {
            if let choices = host.profileChoices { profileChip(choices) }
            Button {
                features.commandBar.open(.currentTab)
            } label: {
                HStack(spacing: 5) {
                    if let page = features.chrome.selectedPage, page.url?.scheme != nil {
                        if page.securityLevel == .secure {
                            Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(ink(0.5, 0.5))
                        } else {
                            Image(systemName: "lock.slash.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(
                                    Color(.displayP3, red: 0xD8 / 255, green: 0x48 / 255, blue: 0x06 / 255))
                        }
                    }
                    ToolbarAddressLabel(
                        url: features.chrome.address, placeholder: "Search or Enter URL…", hostWeight: .regular,
                        color: ink(0.85, 0.8))
                }
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button {
                features.navigation.perform(.copyURL)
            } label: {
                Image(systemName: "link")
                    .font(.system(size: 13))
                    .foregroundStyle(ink(0.3, 0.32))
                    .frame(width: 16, height: 16)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Copy Current URL")
            .odyToolTip("Copy URL")
            .opacity(features.chrome.address == nil ? 0 : 1)
            .padding(.trailing, 7)
        }
        .frame(height: 31)
        .background(RoundedRectangle(cornerRadius: 5).fill(ink(0.05, 0.1)))
    }

    private func profileChip(_ choices: [ProfileEntry]) -> some View {
        let profileID = host.profile
        return Menu {
            ForEach(choices) { profile in
                Toggle(
                    profile.name,
                    isOn: Binding {
                        profile.id == profileID
                    } set: { _ in
                        if profile.id != profileID { host.switchProfile(to: profile.id) }
                    })
            }
        } label: {
            HStack(spacing: 3.5) {
                Image(systemName: "person.fill")
                    .font(.system(size: 8))
                    .frame(width: 14, height: 14)
                    .background(Circle().fill(ink(0.1, 0.1)))
                Text(profileID.map { features.profiles.name(of: $0) } ?? "")
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(ink(0.85, 0.8))
            .padding(.leading, 6.5)
            .padding(.trailing, 8)
            .frame(height: 22)
            .background(Capsule().fill(theme.isDark ? .black.opacity(0.19) : .white.opacity(0.27)))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .odyToolTip("Change profile")
        .padding(.leading, 7.5)
    }

    private var destinationInk: Color {
        guard !theme.isDark, let space = features.little.destination else { return theme.modalButtonGlyph }
        return features.spaces.theme(of: space).primaryColorPalette.shadedDark.color
    }

    private var moveButton: some View {
        HStack(spacing: 0) {
            Button {
                features.little.openInDestination()
            } label: {
                HStack(spacing: 4) {
                    Text("Open in").foregroundStyle(ink(0.5, 0.5))
                    Text(features.little.destinationName ?? "")
                        .foregroundStyle(destinationInk)
                        .lineLimit(1)
                    Text("⌘O")
                        .foregroundStyle(ink(0.54, 0.53))
                        .padding(.horizontal, 3.75)
                        .frame(height: 17)
                        .background(RoundedRectangle(cornerRadius: 3).fill(ink(0.08, 0.07)))
                        .padding(.leading, 2.5)
                }
                .font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 6)
                .frame(maxHeight: .infinity)
                .background(ink(0.04, 0.07).opacity(hoveredSegment == .move ? 1 : 0))
                .contentShape(Rectangle())
            }
            .disabled(features.chrome.selectedPage == nil)
            .onHover { hoveredSegment = $0 ? .move : hoveredSegment == .move ? nil : hoveredSegment }
            ink(0.1, 0.1).frame(width: 1, height: 18).opacity(hoveredSegment == nil ? 1 : 0)
            Button {
                features.little.showsMoveMenu = true
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(hoveredSegment == .menu ? ink(0.4, 0.33) : ink(0.3, 0.25))
                    .frame(width: 28.5)
                    .frame(maxHeight: .infinity)
                    .background(ink(0.04, 0.07).opacity(hoveredSegment == .menu ? 1 : 0))
                    .contentShape(Rectangle())
            }
            .odyToolTip("More Spaces")
            .accessibilityLabel("More Spaces")
            .onHover { hoveredSegment = $0 ? .menu : hoveredSegment == .menu ? nil : hoveredSegment }
        }
        .buttonStyle(.plain)
        .frame(height: 30)
        .background(theme.modalButtonFill)
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(ink(0.06, 0.1), lineWidth: 0.5))
        .opacity(features.little.destinationName == nil ? 0 : 1)
        .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .global)
        } action: {
            features.little.moveButtonFrame = $0
        }
    }
}
