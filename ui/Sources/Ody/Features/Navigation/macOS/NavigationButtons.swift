import AppKit
import ODK
import OdyApplication
import SwiftUI

struct NavigationButtons: View {
    let navigation: NavigationController
    let keyBindings: KeyBindingsClient
    let page: (any Page)?
    let size: CGSize
    let spacing: CGFloat
    var showsReload = true
    var showsHover = false
    var developerReload = false
    @AppStorage("devModeReloadState") private var reloadState = "reload"

    var body: some View {
        let isLoading = page?.isLoading == true
        let target = page.map(PageNavigationTarget.init)
        HStack(spacing: spacing) {
            button("arrow.left", 17, "Go back", "goBack", enabled: navigation.canGoBack(target)) {
                navigation.goBack(target)
            }
            button("arrow.right", 17, "Go forward", "goForward", enabled: page?.canGoForward ?? false) {
                page?.goForward()
            }
            if showsReload {
                HStack(spacing: 0) {
                    button(
                        isLoading ? "xmark" : "arrow.clockwise", 16, "Reload this page", "reloadPage",
                        toolTip: isLoading ? ("Stop loading", "stopLoading") : nil, enabled: page != nil,
                        width: developerReload ? 19 : nil
                    ) {
                        if isLoading {
                            page?.stopLoading()
                        } else if developerReload, reloadState == "forceReload" {
                            page?.reloadBypassingCache()
                        } else {
                            page?.reload()
                        }
                    }
                    if developerReload {
                        PointerMenuButton(menu: reloadMenu) {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .medium))
                                .frame(width: 14, height: size.height)
                        }
                        .accessibilityLabel("Reload Options")
                        .disabled(page == nil)
                    }
                }
            }
        }
        .buttonStyle(ChromeButtonStyle(showsHover: showsHover))
    }

    private func reloadMenu() -> NSMenu {
        let menu = NSMenu()
        let modes = [
            ("Reload", "reload", "reloadPage", { page?.reload() }),
            ("Refresh (Ignore Cache)", "forceReload", "forceReloadPage", { page?.reloadBypassingCache() }),
        ]
        for (title, state, binding, reload) in modes {
            let item = MenuActionItem(title) {
                reloadState = state
                reload()
            }
            item.state = reloadState == state ? .on : .off
            let shortcut = keyBindings.state.shortcut(for: binding)
            item.keyEquivalent = shortcut?.menuKeyEquivalent ?? ""
            item.keyEquivalentModifierMask = shortcut?.modifiers ?? []
            menu.addItem(item)
        }
        menu.addItem(.separator())
        menu.addItem(MenuActionItem("Clear Cookies and Refresh") { page?.clearCookiesAndRefreshPage() })
        return menu
    }

    private func button(
        _ symbol: String, _ points: CGFloat, _ label: String, _ shortcut: String,
        toolTip: (title: String, shortcut: String)? = nil, enabled: Bool, width: CGFloat? = nil,
        action: @escaping () -> Void
    ) -> some View {
        let tip = toolTip ?? (label, shortcut)
        return Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: points))
                .frame(width: width ?? size.width, height: size.height)
        }
        .accessibilityLabel(label)
        .disabled(!enabled)
        .odyToolTip(
            showsHover
                ? OdyToolTipConfiguration(
                    title: tip.title, shortcut: keyBindings.state.shortcut(for: tip.shortcut))
                : nil)
    }
}
