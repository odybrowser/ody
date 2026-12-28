import AppKit
import OdyApplication
import OdyIdentity
import OdyProfiles
import SwiftUI

struct ProfileIndicatorView: View {
    let features: WindowFeatures
    let space: SpaceEntry
    @State private var hovering = false
    @State private var hoveringClear = false
    @Environment(\.theme) private var theme

    var body: some View {
        let pages = features.spacePages
        let incognito = pages.kind == .incognito
        let name = incognito ? "Incognito" : features.profiles.name(of: space.profile)
        HStack(spacing: 0) {
            HStack(spacing: 4) {
                Image(systemName: incognito ? "eye.slash" : "person.crop.circle")
                    .frame(width: 14, height: 14)
                Text(name)
                    .lineLimit(1)
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(theme.secondaryText)
            .padding(.vertical, 4)
            .padding(.horizontal, 6)
            .background(theme.itemFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(incognito ? name : "Profile: \(name)")
            Spacer(minLength: 0)
            if incognito, pages.hasTabs(in: space.id) {
                Button {
                    pages.clearTabs(in: space.id)
                } label: {
                    Text("Clear")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(hoveringClear ? theme.foreground : theme.tertiaryText)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onPagedHover { hoveringClear = $0 }
            } else if pages.kind == .standalone, hovering, pages.hasTabs(in: space.id) {
                MoveToMainWindowButton(features: features)
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 11)
        .frame(maxWidth: .infinity, minHeight: 36)
        .frame(height: 38, alignment: .top)
        .contentShape(Rectangle())
        .onPagedHover { hovering = $0 }
    }
}

private struct MoveToMainWindowButton: View {
    let features: WindowFeatures
    @State private var hovering = false
    @Environment(\.theme) private var theme

    var body: some View {
        Button {
            guard let window = features.spacePages.window, let view = window.contentView else { return }
            let menu = NSMenu()
            menu.autoenablesItems = false
            for space in features.spaces.spaces {
                menu.addItem(
                    MenuActionItem(space.name) { [features] in features.spacePages.moveAllToMainWindow(into: space.id) }
                )
            }
            menu.appearance = window.effectiveAppearance
            menu.popUp(
                positioning: nil, at: view.convert(window.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil),
                in: view)
        } label: {
            Text("Move to…")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(hovering ? theme.foreground : theme.tertiaryText)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .odyToolTip("Move to main window")
    }
}

struct ClearDivider: View {
    let features: WindowFeatures
    let space: SpaceID
    let showsClear: Bool
    var inCard = false
    @State private var hovering = false
    @Environment(\.theme) private var theme

    var body: some View {
        let clearsAll = inCard || features.spacePages.clearsAllTabs(in: space)
        HStack(spacing: 8) {
            Rectangle()
                .fill(theme.separator)
                .frame(height: 0.5)
            if showsClear {
                Button {
                    features.spacePages.clearTabs(in: space)
                } label: {
                    HStack(spacing: 4) {
                        if clearsAll { Image(systemName: "arrow.down") }
                        Text("Clear")
                    }
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(hovering ? theme.foreground : theme.tertiaryText)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onPagedHover { hovering = $0 }
                .odyToolTip(
                    clearsAll ? "Clear Today tabs" : "Clear unselected Today tabs",
                    shortcut: features.chrome.shortcut(for: "clearExplore"))
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 11)
        .frame(height: 24)
    }
}

struct NewTabRow: View {
    let commandBar: CommandBarController
    let isCurrent: Bool
    @State private var hovering = false
    @Environment(\.theme) private var theme

    var body: some View {
        let active = isCurrent && commandBar.bar?.destination == .newTab
        let card = RoundedRectangle(cornerRadius: 12, style: .continuous)
        Button {
            commandBar.open(.newTab)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(active ? theme.foreground : theme.secondaryGlyph)
                    .frame(width: 24, height: 24)
                Text("New Tab")
                    .font(.system(size: 14))
                    .foregroundStyle(active ? theme.foreground : theme.secondaryText)
                Spacer(minLength: 0)
            }
            .padding(.leading, 6)
            .frame(height: 36)
            .background {
                card.fill(active ? theme.selectedCard : hovering ? theme.itemFill : .clear)
                    .shadow(color: active ? theme.selectedShadow : .clear, radius: 1, y: 1)
            }
            .contentShape(card)
        }
        .buttonStyle(.plain)
        .onPagedHover { hovering = $0 }
        .frame(height: 40)
    }
}
