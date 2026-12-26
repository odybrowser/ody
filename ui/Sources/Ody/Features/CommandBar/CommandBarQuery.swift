package struct CommandBarQuery: Equatable, Sendable {
    package var text: String
    package var keyword: String?

    package init(text: String, keyword: String?) {
        self.text = text
        self.keyword = keyword
    }
}

package struct QueryTracker<Submission: Sendable>: Sendable {
    package private(set) var generation = 0
    package private(set) var pending: Submission?

    package init() {}

    package func shows(_ answered: CommandBarQuery?, for query: CommandBarQuery) -> Bool {
        answered?.keyword == query.keyword
    }

    package func answers(_ answered: CommandBarQuery?, _ query: CommandBarQuery) -> Bool {
        query.text.isEmpty || answered == query
    }

    package mutating func edited() { pending = nil }

    package mutating func restart() {
        generation += 1
        pending = nil
    }

    package mutating func submit(
        _ submission: Submission, answered: CommandBarQuery?, for query: CommandBarQuery
    ) -> Submission? {
        guard answers(answered, query) else {
            pending = submission
            return nil
        }
        return submission
    }

    package mutating func arrived(_ answered: CommandBarQuery?, for query: CommandBarQuery) -> Submission? {
        guard let held = pending, answered == query else { return nil }
        pending = nil
        return held
    }
}
