import ODK
import SwiftUI

struct BlockedPopupsSection: View {
    let page: any Page
    let settings: SiteSettingsController
    let dismiss: () -> Void
    @State private var allowed = false
    @State private var offersSetting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(page.blockedPopups.count == 1 ? "Pop-up Blocked" : "Pop-ups Blocked")
                .font(.system(size: 13, weight: .semibold))
            ForEach(page.blockedPopups) { popup in
                let address = popup.url.map(Self.label) ?? "about:blank"
                Button {
                    page.openBlockedPopup(popup.id)
                    dismiss()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "macwindow.badge.plus")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                        Text(address)
                            .font(.system(size: 12))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 4)
                        Text("Open")
                            .font(.system(size: 12, weight: .semibold))
                            .padding(.horizontal, 8)
                            .frame(height: 22)
                            .background(.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
                    }
                    .frame(height: 26)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open blocked pop-up \(address)")
                .odyToolTip(popup.url?.absoluteString ?? address)
            }
            if offersSetting {
                SiteSettingRow(
                    title: "Pop-Ups and Redirects", value: allowed ? "Allowed" : "Blocked",
                    symbol: "macwindow.on.rectangle",
                    isOn: allowed
                ) {
                    settings.allowPopups(!allowed)
                    allowed = settings.allowsPopups
                }
            }
        }
        .onAppear {
            allowed = settings.allowsPopups
            offersSetting = settings.canChangePopups && !settings.settings.contains { $0.type == .popups }
        }
    }

    private static func label(_ url: URL) -> String {
        guard let host = url.host() else { return url.absoluteString }
        return url.path().count > 1 ? host + url.path() : host
    }
}
