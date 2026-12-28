import Foundation

package struct BackgroundPage: Equatable, Sendable {
    package var key: ContentKey
    package var lifecycle: LiveLifecycle
    package var isPresented: Bool
    package var isKept: Bool
    package var holdsFreezeVote: Bool
    package var usedAt: Date
    package var usage: TimeInterval

    package init(
        key: ContentKey, lifecycle: LiveLifecycle, isPresented: Bool, isKept: Bool, holdsFreezeVote: Bool,
        usedAt: Date, usage: TimeInterval
    ) {
        self.key = key
        self.lifecycle = lifecycle
        self.isPresented = isPresented
        self.isKept = isKept
        self.holdsFreezeVote = holdsFreezeVote
        self.usedAt = usedAt
        self.usage = usage
    }
}

package enum BackgroundAction: Hashable, Sendable {
    case freeze(ContentKey)
    case discard(ContentKey)

    package var key: ContentKey {
        switch self {
        case .freeze(let key), .discard(let key): key
        }
    }
}

package struct BackgroundPolicy: Sendable {
    package struct Noted: Equatable, Sendable {
        package var action: BackgroundAction
        package var answer: LifecycleAnswer
        package var at: Date
    }

    package var settings: OptimizerSettings
    package private(set) var noted: [BackgroundAction: Noted] = [:]

    package init(settings: OptimizerSettings) {
        self.settings = settings
    }

    package func actions(for pages: [BackgroundPage], at now: Date) -> [BackgroundAction] {
        let recent = Set(pages.sorted { $0.usedAt > $1.usedAt }.prefix(settings.keptRecent).map(\.key))
        return pages.sorted { $0.usedAt < $1.usedAt }.compactMap { page in
            guard !page.isPresented, !page.isKept, page.lifecycle != .discarded else { return nil }
            let discard = BackgroundAction.discard(page.key)
            let freeze = BackgroundAction.freeze(page.key)
            let isDue =
                page.usage >= settings.discardAfter || now.timeIntervalSince(page.usedAt) >= settings.fallbackAfter
            if isDue, !recent.contains(page.key), !waits(discard, at: now) { return discard }
            if page.usage >= settings.freezeAfter, !page.holdsFreezeVote, !waits(freeze, at: now) { return freeze }
            return nil
        }
    }

    package mutating func note(_ answer: LifecycleAnswer, to action: BackgroundAction, at now: Date) {
        noted[action] = Noted(action: action, answer: answer, at: now)
    }

    package mutating func keep(_ keys: Set<ContentKey>) {
        noted = noted.filter { keys.contains($0.key.key) }
    }

    private func waits(_ action: BackgroundAction, at now: Date) -> Bool {
        guard let last = noted[action], last.answer != .done else { return false }
        return now.timeIntervalSince(last.at) < settings.retryAfter
    }
}
