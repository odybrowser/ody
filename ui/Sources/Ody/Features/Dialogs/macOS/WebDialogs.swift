import ODK
import Observation

@MainActor
@Observable
final class WebDialogs {
    private(set) var shown: WebDialog?

    func show(_ dialog: WebDialog) {
        if shown == nil { shown = dialog }
    }

    func closed(_ dialog: WebDialog) {
        if shown === dialog { shown = nil }
    }
}
