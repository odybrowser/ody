import AppKit
import ODK
import OdyApplication
import OdyCapture
import OdyDomain
import SwiftUI

struct SiteControlsView: View {
    let features: WindowFeatures
    let page: (any Page)?
    let isSecure: Bool
    let isInternal: Bool
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let page {
                PageActionsRow(chrome: features.chrome, capture: features.capture, page: page, dismiss: dismiss)
                    .padding(.bottom, 10)
            }
            ExtensionsSection(extensions: features.extensions, dismiss: dismiss)
                .padding(.bottom, 15)
            if let page, !page.blockedPopups.isEmpty {
                BlockedPopupsSection(page: page, settings: features.siteSettings, dismiss: dismiss)
                    .padding(.bottom, 15)
            }
            SiteSettingsSection(
                settings: features.siteSettings, developer: features.developer, chrome: features.chrome,
                dismiss: dismiss)
            if !isInternal {
                Divider().padding(.top, 8).padding(.bottom, 10)
                HStack {
                    Button {
                        page?.showCertificateDialog()
                        dismiss()
                    } label: {
                        Label(isSecure ? "Secure" : "Insecure", systemImage: isSecure ? "lock.fill" : "lock.slash.fill")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(isSecure ? AnyShapeStyle(.primary) : AnyShapeStyle(Color.orange))
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Menu {
                        Button("Clear Cache") { page?.reloadBypassingCache() }
                        Button("Clear Cookies") { page?.clearCookiesAndRefreshPage() }
                        Divider()
                        Button("Manage Extensions…") {
                            dismiss()
                            features.extensions.perform(.manage)
                        }
                        Button("Add Extension…") {
                            dismiss()
                            features.extensions.perform(.add)
                        }
                        Divider()
                        Button("All Site Settings…") { openAllSiteSettings() }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 13, weight: .bold))
                            .frame(width: 28, height: 28)
                            .background(.primary.opacity(0.06), in: Circle())
                    }
                    .menuStyle(.button)
                    .buttonStyle(.plain)
                    .menuIndicator(.hidden)
                    .fixedSize()
                }
            }
        }
        .padding(10)
        .frame(width: 236)
        .background(SiteControlsHitTestAnchor(browserWindow: features.chrome.window))
        .modifier(SiteControlsAppearance(theme: features.chrome.theme))
    }

    private func openAllSiteSettings() {
        dismiss()
        features.siteSettings.showDetails()
    }
}

struct SiteControlsAppearance: ViewModifier {
    let theme: WindowTheme
    @Environment(\.windowColorScheme) private var scheme

    func body(content: Self.Content) -> some View {
        let ink = scheme == .dark ? Color.white : .black
        content
            .foregroundStyle(ink.opacity(0.75), ink.opacity(0.5), ink.opacity(0.35))
            .tint(theme.semanticColorPalette[scheme].maxContrastColor.color)
            .environment(\.colorScheme, scheme)
    }
}

private struct SiteControlsHitTestAnchor: NSViewRepresentable {
    let browserWindow: NSWindow?

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        (browserWindow?.contentView as? KeyboardShortcutInterceptionView)?.siteControlsContent = view
    }
}

private struct PageActionsRow: View {
    let chrome: any PageChrome
    let capture: CaptureController
    let page: any Page
    let dismiss: () -> Void

    var body: some View {
        let shortcuts = chrome.keyBindings.state
        HStack(spacing: 8) {
            PageActionTile(title: "Share") {
                if let url = page.url {
                    NSMenu.sharing(url).popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
                }
            } label: {
                Image(systemName: "square.and.arrow.up")
            }
            .disabled(!AddressSharing.allows(page.url))
            PageActionTile(title: "Copy URL", shortcut: shortcuts.shortcut(for: "copyCurrentURL")) {
                dismiss()
                chrome.copyAddress(of: page)
            } label: {
                Image(systemName: "link")
            }
            .disabled(page.url == nil)
            PageActionTile(
                title: "Capture a portion of this page", shortcut: shortcuts.shortcut(for: "capturePage")
            ) {
                dismiss()
                capture.startRegion(on: page)
            } label: {
                Image(systemName: "camera")
            }
            if ModifierFlagsObserver.shared.modifierFlags.contains(.option) {
                PageActionTile(title: "Capture in Portrait Mode") {
                    dismiss()
                    capture.perform(.portrait, on: page)
                } label: {
                    Image(systemName: "camera.macro")
                        .font(.system(size: 10))
                        .frame(width: 17, height: 13)
                        .overlay { RoundedRectangle(cornerRadius: 2.5).strokeBorder(lineWidth: 1.2) }
                }
            } else {
                PageActionTile(
                    title: "Capture the full page", shortcut: shortcuts.shortcut(for: "captureFullPage")
                ) {
                    dismiss()
                    capture.captureFullPage(of: page)
                } label: {
                    Image(systemName: "text.viewfinder")
                }
            }
        }
    }
}

private struct PageActionTile<Label: View>: View {
    let title: String
    var shortcut: ARCKeyboardShortcut?
    let action: () -> Void
    @ViewBuilder let label: Label
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8)
        Button(action: action) {
            label
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.primary.opacity(isEnabled ? 1 : 0.35))
                .frame(width: 48, height: 32)
                .background(scheme == .dark ? Color.black.opacity(0.3) : .white, in: shape)
                .overlay { shape.strokeBorder(.primary.opacity(scheme == .dark ? 0.12 : 0.08), lineWidth: 0.5) }
                .shadow(color: .black.opacity(scheme == .dark ? 0.4 : 0.16), radius: 1.5, y: 1)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .odyToolTip(title, shortcut: shortcut)
    }
}
