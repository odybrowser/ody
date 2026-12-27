import CoreGraphics
import Foundation
import Observation
import OdyIdentity

@MainActor
package protocol LittleHost: AnyObject {
    var entryPoint: LittleBrowserEntryPoint? { get }
    var profile: ProfileID? { get }
    var hasSelection: Bool { get }
    var hasFrontPage: Bool { get }
    var tipCount: Int { get set }
    func destination(for profile: ProfileID) -> SpaceID?
    func name(of space: SpaceID) -> String?
    func moveSelection(to space: SpaceID)
}

@MainActor
@Observable
package final class LittleController: CommandHandling {
    package var showsMoveMenu = false
    package var moveButtonFrame = CGRect.zero
    package private(set) var showsTip = false
    package private(set) var destination: SpaceID?
    @ObservationIgnored private let host: any LittleHost

    package init(host: any LittleHost) {
        self.host = host
    }

    package var destinationName: String? { destination.flatMap(host.name) }

    package func updateDestination() {
        guard let profile = host.profile else { return }
        destination = host.destination(for: profile)
    }

    package func openInDestination() {
        if let destination { move(to: destination) }
    }

    package func move(to space: SpaceID) {
        showsMoveMenu = false
        guard host.entryPoint != nil, host.hasSelection else { return }
        host.moveSelection(to: space)
    }

    package func showTipIfDue() {
        guard let entryPoint = host.entryPoint,
            LittleTip.isDue(for: entryPoint, isShown: showsTip, count: host.tipCount)
        else { return }
        host.tipCount += 1
        showsTip = true
    }

    package func dismissTip() { showsTip = false }

    package func state(of command: LittleCommand) -> CommandState {
        let name = destinationName
        switch command {
        case .showMoveMenu: return .enabled(name != nil)
        case .openInDestination:
            return CommandState(
                isEnabled: name != nil && host.hasFrontPage, title: "Open in \(name ?? "")", isHidden: false)
        }
    }

    package func perform(_ command: LittleCommand) {
        switch command {
        case .showMoveMenu: showsMoveMenu = true
        case .openInDestination: openInDestination()
        }
    }
}
