import Foundation
import ODK
import OdyApplication
import OdyIdentity

@MainActor
struct PageNavigationTarget: NavigationTarget {
    let subject: any Page

    init(_ subject: any Page) {
        self.subject = subject
    }

    var page: PageID { PageID(subject.id) }
    var address: URL? { subject.url }
    var canGoBack: Bool { subject.canGoBack }
    var canGoForward: Bool { subject.canGoForward }
    var isLoading: Bool { subject.isLoading }
    var canCast: Bool { subject.canCast }
    var selectedText: String { subject.selectedText }
    var zoomFactor: Float { subject.zoomFactor }
    var isScaled: Bool { subject.isPageScaled }

    func perform(_ action: PageAction) {
        switch action {
        case .back: subject.goBack()
        case .forward: subject.goForward()
        case .reload: subject.reload()
        case .reloadBypassingCache: subject.reloadBypassingCache()
        case .clearCookiesAndRefresh: subject.clearCookiesAndRefreshPage()
        case .stop: subject.stopLoading()
        case .save: subject.savePage()
        case .print: subject.print()
        case .cast: subject.cast()
        }
    }

    func load(_ address: URL) { subject.load(address) }
    func setZoomFactor(_ factor: Float) { subject.setZoomFactor(factor) }
    func resetZoom() { subject.resetZoomAndScaleFactors() }

    func find(_ text: String, step: FindStep, selectingMatch: Bool) {
        let direction: FindDirection =
            switch step {
            case .current: .current
            case .forward: .forward
            case .backward: .backward
            }
        subject.find(text, direction: direction, findMatch: selectingMatch)
    }

    func stopFinding() { subject.stopFinding() }
    func takeKeyboard() { subject.activate() }
}
