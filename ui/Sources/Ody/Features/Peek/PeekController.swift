import Foundation
import Observation
import OdyDomain

@MainActor
package protocol PeekHost: AnyObject {
    var front: PeekFront? { get }
    var blocksExit: Bool { get }
    var shownSpaceName: String? { get }
    var exitBinding: PeekDismissal.ExitBinding { get }
    var splitOffer: PeekSplitOffer? { get }

    func stopLoadingFront() -> Bool
    func situation(expanding source: PeekAnchorage) -> PeekExpansion.Situation?
    func expand(_ front: PeekFront, as expansion: PeekExpansion)
    func close(_ front: PeekFront, animated: Bool)
    func addToSplit()
}

package enum PeekSplitOffer: Equatable, Sendable { case create, add }

@MainActor
@Observable
package final class PeekController: CommandHandling {
    @ObservationIgnored package weak var host: (any PeekHost)?
    package private(set) var archived: ArchiveEntryID?
    @ObservationIgnored private var awaiting: (page: PageID, wait: Task<Void, Never>)?

    package init() {}

    package func state(of command: PeekCommand) -> CommandState {
        let front = host?.front
        switch command {
        case .exit: return .enabled(front != nil && host?.blocksExit == false)
        case .expand:
            return CommandState(
                isEnabled: front != nil,
                title: front != nil ? "Open in \(host?.shownSpaceName ?? "")" : "Expand Peek", isHidden: front == nil)
        }
    }

    package func perform(_ command: PeekCommand) {
        switch command {
        case .exit: close()
        case .expand: expand()
        }
    }

    package func close(animated: Bool = true) {
        if let front = host?.front { host?.close(front, animated: animated) }
    }

    package func expand() {
        guard let host, let front = host.front, let situation = host.situation(expanding: front.source) else {
            return
        }
        if case .archived = front.source { archived = nil }
        host.expand(front, as: PeekExpansion(situation))
    }

    package var splitOffer: PeekSplitOffer? { host?.splitOffer }

    package func addToSplit() { host?.addToSplit() }

    package func preview(_ entry: ArchiveEntryID?) {
        archived = entry
    }

    package func ended(_ source: PeekAnchorage) {
        if case .archived(let entry) = source, entry == archived { archived = nil }
    }

    package func escapePressed(consumedKeyDown: Bool, isEditingText: Bool, by page: PageID) {
        guard let host, !host.stopLoadingFront() else { return }
        let decision = PeekDismissal(
            consumedKeyDown: consumedKeyDown, isEditingText: isEditingText, exit: host.exitBinding,
            isFront: host.front?.page == page, isAwaiting: awaiting?.page == page)
        switch decision {
        case .ignore: return
        case .close: close()
        case .confirm:
            endConfirmation()
            let wait = Task { [weak self] in
                try? await Task.sleep(for: .seconds(1), tolerance: .zero)
                if !Task.isCancelled, self?.awaiting?.page == page { self?.awaiting = nil }
            }
            awaiting = (page, wait)
        }
    }

    package func closing(_ page: PageID) {
        if awaiting?.page == page { endConfirmation() }
    }

    package var isAwaitingConfirmation: Bool { awaiting != nil }

    private func endConfirmation() {
        awaiting?.wait.cancel()
        awaiting = nil
    }
}
