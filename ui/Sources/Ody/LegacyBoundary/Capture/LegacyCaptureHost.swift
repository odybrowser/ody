import AppKit
import ODK
import OdyApplication
import OdyDomain

@MainActor
final class LegacyCaptureHost: CaptureHost {
    weak var model: WindowModel?

    var window: NSWindow? { model?.window }
    var frontPage: (any Page)? { model?.frontPage }
    var theme: WindowTheme { model.flatMap { model in model.space.map(model.features.spaces.theme(of:)) } ?? .default }
    var topBarColors: TopBarColorClient {
        guard let model else { preconditionFailure("capture asked for colours after its window closed") }
        return model.topBarColors
    }

    var downloadFolder: URL? {
        guard let model else { return nil }
        return model.profileID.flatMap { model.engine.browserContext(id: $0).preferences.downloadDirectory }
    }

    func select(_ tab: UUID) { model?.select(tab) }

    func show(_ notice: CaptureNotice, on page: UUID) {
        if case .fullPageCopied(let file) = notice {
            model?.present(.screenshotCopied(file), at: .windowContent(page))
        } else if let text = notice.text {
            model?.present(.capture(text), at: .windowContent(page))
        }
    }

    func dismissNotice() { model?.dismissToast() }
}
