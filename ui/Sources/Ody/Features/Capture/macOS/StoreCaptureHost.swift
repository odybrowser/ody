import AppKit
import ODK
import OdyApplication
import OdyCapture
import OdyDomain
import OdyIdentity

@MainActor
final class StoreCaptureHost: CaptureHost {
    weak var scope: WindowScope?
    let topBarColors: TopBarColorClient

    init(topBarColors: TopBarColorClient) {
        self.topBarColors = topBarColors
    }

    var window: NSWindow? { scope?.window }
    var frontPage: (any Page)? { scope?.front.page }
    var theme: WindowTheme { scope?.theme ?? .default }

    var downloadFolder: URL? {
        guard let scope, let profile = scope.profile else { return nil }
        return scope.app.engine.browserContext(id: profile.rawValue).preferences.downloadDirectory
    }

    func select(_ tab: UUID) { scope?.switching.select(ContentID(tab)) }

    func show(_ notice: CaptureNotice, on page: UUID) {
        if case .fullPageCopied(let file) = notice {
            scope?.features.toasts.present(.screenshotCopied(file), at: .windowContent(page))
        } else if case .fullPageCopyFailed(let file) = notice {
            scope?.features.toasts.present(.screenshotCopyFailed(file), at: .windowContent(page))
        } else if case .saveFailed(let file, let reason) = notice {
            scope?.features.toasts.present(.screenshotSaveFailed(file, reason: reason), at: .windowContent(page))
        } else if let text = notice.text {
            scope?.features.toasts.present(.capture(text), at: .windowContent(page))
        }
    }

    func dismissNotice() { scope?.features.toasts.dismiss() }
}

@MainActor
final class StoreToastHost: ToastHost {
    weak var scope: WindowScope?

    var theme: WindowTheme { scope?.theme ?? .default }

    func editShortcut(_ identifier: String) { scope?.app.showShortcut(identifier) }

    func reveal(_ content: UUID) {
        guard let scope, let space = scope.records.space(of: ContentID(content)) else { return }
        scope.features.toasts.dismiss()
        scope.library.exit()
        scope.switching.selectSpace(space)
        scope.switching.select(ContentID(content))
    }

    func show(_ content: UUID) { scope?.switching.reveal(ContentID(content)) }

    func save(_ capture: URL) { scope?.features.capture.saveFullPage(capture) }
}
