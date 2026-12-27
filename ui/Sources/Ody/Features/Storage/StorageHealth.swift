import OdyDomain

@MainActor
package final class StorageHealth {
    package enum Notice: Equatable, Sendable {
        case unsaved
        case refusing
    }

    package var present: (Notice) -> Bool = { _ in false }
    package var clear: () -> Void = {}
    package var repeated: () -> Void = {}
    package private(set) var isFailing = false
    package private(set) var announced: Notice?
    private let sustainedFailures: Int

    package init(sustainedFailures: Int) {
        self.sustainedFailures = sustainedFailures
    }

    package func update(failure: WriteFailure?, isBlocked: Bool) {
        isFailing = failure != nil || isBlocked
        guard isFailing else { return recover() }
        if announced == nil, let failure, failure.attempts >= sustainedFailures { announce(.unsaved) }
    }

    package func refused(isBookkeeping: Bool) {
        guard !isBookkeeping else { return }
        if announced == .refusing { repeated() } else { announce(.refusing) }
    }

    package func remind() {
        if isFailing, let announced { announce(announced) }
    }

    private func announce(_ notice: Notice) {
        if present(notice) { announced = notice }
    }

    private func recover() {
        if announced == .unsaved { clear() }
        announced = nil
    }
}

extension TabEdit {
    package var isBookkeeping: Bool {
        switch self {
        case .expect, .recognizeWindow, .retireWindow, .reportPage, .linkSession, .markViewed, .putArchive,
            .putTransfer, .deleteTransfer:
            true
        case .archive(_, let reason, _), .archiveContent(_, let reason, _): reason == .auto
        default: false
        }
    }
}

extension [TabEdit] {
    package var isBookkeeping: Bool {
        allSatisfy(\.isBookkeeping)
            || contains {
                switch $0 {
                case .putTransfer, .deleteTransfer: true
                default: false
                }
            }
    }
}

extension ApplicationEdit {
    package var isBookkeeping: Bool {
        if case .reopenWindow = self { false } else { true }
    }
}
