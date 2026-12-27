import Foundation
import OdyIdentity

@MainActor
final class OpenWindows {
    private(set) var all: [WindowScope] = []

    func add(_ scope: WindowScope) {
        all.append(scope)
    }

    func remove(_ window: WindowID) {
        all.removeAll { $0.id == window }
    }

    func scope(_ window: WindowID) -> WindowScope? { all.first { $0.id == window } }

    func others(than window: WindowID) -> [WindowScope] { all.filter { $0.id != window } }

    var regular: [WindowScope] { all.filter { $0.kind == .regular } }
}
