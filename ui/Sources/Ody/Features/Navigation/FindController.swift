import Foundation
import Observation
import OdyIdentity

@MainActor
@Observable
package final class FindController: CommandHandling {
    @ObservationIgnored package weak var host: (any NavigationHost)?
    private var sessions: [PageID: FindSession] = [:]
    @ObservationIgnored private var lastQuery: String?

    package init() {}

    package func session(on target: any NavigationTarget) -> FindSession? {
        sessions[target.page].flatMap { $0.address == target.address ? $0 : nil }
    }

    package func state(of command: FindCommand) -> CommandState {
        guard let target = host?.destination else { return .disabled }
        let open = session(on: target) != nil
        switch command {
        case .show: return .enabled
        case .next, .previous: return .enabled(open)
        case .useSelection: return .enabled(open && !target.selectedText.isEmpty)
        }
    }

    package func perform(_ command: FindCommand) {
        switch command {
        case .show: begin()
        case .next: next(forward: true)
        case .previous: next(forward: false)
        case .useSelection: useSelection()
        }
    }

    package func begin() {
        guard let target = host?.destination else { return }
        let open = session(on: target)
        let prefill = FindSession.prefill(from: target.selectedText)
        let text = prefill ?? open?.text ?? lastQuery ?? ""
        sessions[target.page] = FindSession(address: target.address, text: text, matches: open?.matches)
        target.find(text, step: .current, selectingMatch: prefill == nil)
    }

    package func update(_ text: String, on target: any NavigationTarget) {
        guard var session = session(on: target) else { return }
        session.text = text
        sessions[target.page] = session
        lastQuery = text
        target.find(text, step: .current, selectingMatch: true)
    }

    package func next(forward: Bool, on target: (any NavigationTarget)? = nil) {
        guard let target = target ?? host?.destination, let session = session(on: target) else { return }
        target.find(session.text, step: forward ? .forward : .backward, selectingMatch: true)
    }

    package func useSelection() {
        guard let target = host?.destination, !target.selectedText.isEmpty else { return }
        update(target.selectedText, on: target)
    }

    package func fieldFocused(on page: PageID) {
        sessions[page]?.focusesField = false
    }

    package func dismiss(on target: any NavigationTarget, returningKeyboard: Bool = true) {
        guard sessions.removeValue(forKey: target.page) != nil else { return }
        target.stopFinding()
        if returningKeyboard { target.takeKeyboard() }
    }

    package func found(_ matches: FindMatches, on page: PageID) {
        sessions[page]?.matches = matches
    }

    package func closed(_ page: PageID) {
        sessions[page] = nil
    }
}
