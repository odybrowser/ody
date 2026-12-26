import ODK
import OdyApplication
import OdyDomain
import SwiftUI

struct PermissionRequestView: View {
    let prompt: PermissionPrompt<PagePermissionRequest>
    let theme: WindowTheme
    let request: PagePermissionRequest

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: request.kinds.first?.symbol ?? "hand.raised.fill")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(.primary.opacity(0.08)))
                Text(Self.question(for: request))
                    .font(.system(size: 13, weight: .medium))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 8) {
                Button("Not Now") { prompt.respond(to: request, with: .deny) }
                    .buttonStyle(PromptButtonStyle(fill: 0.06))
                Button("Allow") { prompt.respond(to: request, with: .allow) }
                    .buttonStyle(PromptButtonStyle(fill: 0.16))
            }
        }
        .padding(12)
        .frame(width: 236)
        .modifier(SiteControlsAppearance(theme: theme))
        .onDisappear { prompt.promptClosed() }
    }

    static func question(for request: PagePermissionRequest, site: String? = nil) -> String {
        let site = site ?? request.nameOrOrigin
        if request.kinds.count == 1 {
            switch request.kinds[0] {
            case .notifications: return "Allow \(site) to send you notifications?"
            case .idleDetection: return "Allow \(site) to know when you're actively using this device?"
            case .multipleDownloads: return "Allow \(site) to download multiple files?"
            case .quota: return "Allow \(site) to store files on your device?"
            default: break
            }
        }
        return "Allow \(site) to access your \(request.kinds.map(\.promptName).joined(separator: ", "))?"
    }
}

private struct PromptButtonStyle: ButtonStyle {
    let fill: Double

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 32)
            .background(
                RoundedRectangle(cornerRadius: 8).fill(.primary.opacity(configuration.isPressed ? fill + 0.08 : fill))
            )
            .contentShape(Rectangle())
    }
}

extension PermissionPrompt where Request == PagePermissionRequest {
    func respond(to request: PagePermissionRequest, with response: PermissionResponse) {
        if answer(request) { request.respond(response) }
    }

    func promptClosed() {
        closed()?.respond(.dismiss)
    }
}
