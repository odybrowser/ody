import ODK
import OdyApplication
import OdyDomain
import SwiftUI

struct PageNotices: ViewModifier {
    let toasts: ToastCenter
    let page: (any Page)?

    private struct Blocked: Equatable {
        var page: UUID?
        var count = 0
    }

    func body(content: Self.Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let confirmation = page?.confirmations.first {
                    ConfirmationBanner(confirmation: confirmation, theme: toasts.host?.theme ?? .default)
                        .padding(.top, 8)
                        .padding(.horizontal, 12)
                        .id(confirmation.id)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.18), value: page?.confirmations.first?.id)
            .onChange(of: Blocked(page: page?.id, count: page?.blockedPopups.count ?? 0)) { old, new in
                guard let id = new.page, old.page == id, new.count > old.count else { return }
                let message = ToastMessage.popupBlocked(count: new.count)
                toasts.present(message, at: .windowContent(id))
                if let text = message.text { AccessibilityNotification.Announcement(text).post() }
            }
    }
}

struct ConfirmationBanner: View {
    let confirmation: PageConfirmation
    let theme: WindowTheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: confirmation.kind.symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(confirmation.message)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            Spacer(minLength: 4)
            if let label = confirmation.cancelLabel {
                Button(label) { confirmation.respond(.cancel) }
                    .buttonStyle(ConfirmationButtonStyle(fill: 0.06))
            }
            if let label = confirmation.acceptLabel {
                Button(label) { confirmation.respond(.accept) }
                    .buttonStyle(ConfirmationButtonStyle(fill: 0.16))
            }
            Button {
                confirmation.respond(.dismiss)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .frame(maxWidth: 560)
        .background(.regularMaterial, in: shape)
        .overlay(shape.strokeBorder(.primary.opacity(0.12), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
        .modifier(SiteControlsAppearance(theme: theme))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(confirmation.kind.title)
    }
}

private struct ConfirmationButtonStyle: ButtonStyle {
    let fill: Double

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 12)
            .frame(minHeight: 26)
            .background(
                RoundedRectangle(cornerRadius: 7).fill(.primary.opacity(configuration.isPressed ? fill + 0.08 : fill))
            )
            .contentShape(Rectangle())
    }
}

extension PageConfirmation.Kind {
    fileprivate var symbol: String {
        switch self {
        case .extensionDebugger: "ladybug.fill"
        case .incognitoConnection: "puzzlepiece.extension.fill"
        case .devToolsFolder: "folder.fill"
        }
    }

    fileprivate var title: String {
        switch self {
        case .extensionDebugger: "Extension debugging"
        case .incognitoConnection: "Extension connection request"
        case .devToolsFolder: "Developer tools folder access"
        }
    }
}
