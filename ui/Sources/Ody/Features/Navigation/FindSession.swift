import Foundation

package struct FindMatches: Equatable, Sendable {
    package var count: Int
    package var active: Int

    package init(count: Int, active: Int) {
        self.count = count
        self.active = active
    }
}

package struct FindSession: Equatable, Sendable {
    package static let maxPrefillLength = 40

    package let address: URL?
    package var text: String
    package var matches: FindMatches?
    package var focusesField = true

    package static func prefill(from selection: String) -> String? {
        let line = selection.replacing(/\r\n|\r|\n/, with: " ").trimmingCharacters(in: .whitespaces)
        return !selection.isEmpty && line.count <= maxPrefillLength ? line : nil
    }
}
