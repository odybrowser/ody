import Foundation

package struct ExtensionPicker: Equatable, Sendable {
    package let id = UUID()
    package var focusedExtension: String?
    package var isHosted = false

    package init(focusedExtension: String?) {
        self.focusedExtension = focusedExtension
    }

    package mutating func moveFocus(by step: Int, among ids: [String]) {
        guard !ids.isEmpty else { return }
        let index = focusedExtension.flatMap(ids.firstIndex)
        focusedExtension = ids[index.map { ($0 + step + ids.count) % ids.count } ?? 0]
    }
}

package enum ExtensionPages {
    package static let store = URL(string: "https://chromewebstore.google.com/category/extensions")!
    package static let manage = URL(string: "chrome://extensions/")!
}
