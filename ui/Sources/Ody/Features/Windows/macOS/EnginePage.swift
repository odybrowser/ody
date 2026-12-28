import Foundation
import ODK
import OdyApplication
import OdyIdentity

@MainActor
final class EnginePage: LivePage {
    let page: any Page
    let id: PageID

    init(_ page: any Page) {
        self.page = page
        id = PageID(page.id)
    }

    var addresses: [URL] { [page.committedURL, page.url].compactMap(\.self) }

    func move(to window: WindowID) -> Bool { page.move(toWindow: window.rawValue) }
    func requestClose() { page.close() }
    func release() { page.drop() }

    var lifecycle: LiveLifecycle {
        switch page.lifecycle {
        case .active: .active
        case .frozen: .frozen
        case .discarded: .discarded
        }
    }

    var holdsFreezeVote: Bool { page.holdsFreezeVote }
    func requestsInFlight() async -> Int? { await page.requestsInFlight() }
    func discard() -> LifecycleAnswer { LifecycleAnswer(page.discard()) }
    func voteToFreeze() -> LifecycleAnswer { LifecycleAnswer(page.voteToFreeze()) }
    func releaseFreezeVote() { page.releaseFreezeVote() }
}

extension LifecycleAnswer {
    fileprivate init(_ outcome: LifecycleOutcome) {
        switch outcome {
        case .done: self = .done
        case .refused(let blocks): self = .refused(Set(blocks.map(LifecycleHold.init)))
        case .unknown: self = .unknown
        case .failed: self = .failed
        }
    }
}

extension LifecycleHold {
    fileprivate init(_ block: LifecycleBlock) {
        self =
            switch block {
            case .visible: .visible
            case .recentlyVisible: .recentlyVisible
            case .playback: .playback
            case .capture: .capture
            case .connection: .connection
            case .unsavedInput: .unsavedInput
            case .pendingWork: .pendingWork
            case .notifications: .notifications
            case .devTools: .devTools
            case .optedOut: .optedOut
            case .unsupported: .unsupported
            case .discarded: .discarded
            case .discardAttempted: .discardAttempted
            }
    }
}
