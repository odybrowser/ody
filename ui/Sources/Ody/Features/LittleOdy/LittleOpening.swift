import Foundation
import OdyIdentity

package enum LittleOpening: Equatable, Sendable {
    case reuse(WindowID)
    case create(profile: ProfileID, isPresented: Bool)

    package struct Open: Equatable, Sendable {
        package var window: WindowID
        package var shown: LittleShownPage?

        package init(window: WindowID, shown: LittleShownPage?) {
            self.window = window
            self.shown = shown
        }
    }

    package struct Profiles: Equatable, Sendable {
        package var requested: ProfileID?
        package var ofFrontStandardWindow: ProfileID?
        package var firstInEngine: ProfileID?
        package var fallback: ProfileID

        package init(
            requested: ProfileID?, ofFrontStandardWindow: ProfileID?, firstInEngine: ProfileID?, fallback: ProfileID
        ) {
            self.requested = requested
            self.ofFrontStandardWindow = ofFrontStandardWindow
            self.firstInEngine = firstInEngine
            self.fallback = fallback
        }

        package var chosen: ProfileID { requested ?? ofFrontStandardWindow ?? firstInEngine ?? fallback }
    }

    package init(
        _ entryPoint: LittleBrowserEntryPoint, claimsEngineWindow: Bool, frontToBack open: [Open], profiles: Profiles
    ) {
        if let url = entryPoint.url, let reused = open.first(where: { $0.shown?.isReused(for: url) == true }) {
            self = .reuse(reused.window)
        } else {
            self = .create(profile: profiles.chosen, isPresented: entryPoint.url != nil || claimsEngineWindow)
        }
    }
}
