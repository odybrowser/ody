import Foundation

package struct RestoreContents: Equatable, Sendable {
    package let tabs: Int
    package let spaces: Int
    package let outline: String

    package init(tabs: Int, spaces: Int, outline: String) {
        self.tabs = tabs
        self.spaces = spaces
        self.outline = outline
    }

    package var summary: String { Self.summary(tabs: tabs, spaces: spaces) }

    package static func summary(tabs: Int, spaces: Int) -> String {
        "\(count(tabs, "tab")) in \(count(spaces, "Space"))"
    }

    package static func count(_ number: Int, _ noun: String) -> String {
        "\(number) \(noun)\(number == 1 ? "" : "s")"
    }
}

package struct RestorePoint: Identifiable, Equatable, Sendable {
    package let id: String
    package let date: Date
    package let contents: RestoreContents?

    package init(id: String, date: Date, contents: RestoreContents?) {
        self.id = id
        self.date = date
        self.contents = contents
    }
}

@MainActor
package struct RestoreDataSource {
    package var points: @MainActor () -> [RestorePoint]
    package var current: @MainActor () -> String
    package var restore: @MainActor (RestorePoint) throws -> Void

    package init(
        points: @escaping @MainActor () -> [RestorePoint], current: @escaping @MainActor () -> String,
        restore: @escaping @MainActor (RestorePoint) throws -> Void
    ) {
        self.points = points
        self.current = current
        self.restore = restore
    }
}
