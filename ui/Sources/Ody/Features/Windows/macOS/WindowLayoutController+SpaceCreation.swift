import AppKit
import Observation
import OdyApplication
import OdyDomain
import SwiftUI

extension WindowLayoutController {
    func updatePull() {
        var overshoot: CGFloat = 0
        if pullAllowed == true, let last = pager.pages.last, let origin = pager.origin(of: last.id) {
            overshoot = max(pagerPosition - origin, 0)
        }
        spaceCreationPull.progress = min(overshoot / 20, 1)
        springPull(to: min(overshoot / 13.5, 1))
        guard pager.isTracking else { return }
        let armed = spaceCreationPull.progress >= 1
        guard armed != (pullArmedAt != nil) else { return }
        pullArmedAt = armed ? CACurrentMediaTime() : nil
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }

    func springPull(to target: CGFloat) {
        guard target != pullTarget, let window = view.window else { return }
        pullTarget = target
        pullTicker.start(in: window) { [weak self] in
            guard let self else { return }
            let now = CACurrentMediaTime()
            let dt = min(now - (pullTick ?? now), 1.0 / 60)
            pullTick = now
            let omega = 2 * Double.pi / 0.4
            let offset = spaceCreationPull.reveal - pullTarget
            pullVelocity += (-omega * omega * offset - 2 * 0.8 * omega * pullVelocity) * dt
            let reveal = spaceCreationPull.reveal + pullVelocity * dt
            if abs(reveal - pullTarget) < 0.001, abs(pullVelocity) < 0.01 {
                spaceCreationPull.reveal = pullTarget
                (pullVelocity, pullTick) = (0, nil)
                pullTicker.stop()
            } else {
                spaceCreationPull.reveal = reveal
            }
        }
    }

    func trackPull() {
        guard !pager.isTracking else {
            if pullAllowed == nil {
                let last = model.spaceIDs.last.map(WindowLayoutPage.space)
                pullAllowed =
                    model.features.spaces.creation == nil && model.isRegular
                    && pager.selectedPageID == last
            }
            return
        }
        pullAllowed = nil
        let armedAt = pullArmedAt
        pullArmedAt = nil
        guard let armedAt, CACurrentMediaTime() - armedAt > 0.1 else { return }
        model.features.spaces.beginCreation()
    }

    func fadeSpaceCreation(_ fade: SpaceCreationFade) {
        toolTipController.dismiss()
        guard let window = view.window else { return finishSpaceCreationFade() }
        let now = CACurrentMediaTime()
        let start = runningFade == nil ? now : now - max(0, 0.25 - (now - fadeStart))
        (runningFade, fadeStart) = (fade, start)
        fadeTicker.start(in: window) { [weak self] in
            guard let self, runningFade != nil else { return }
            let time = CACurrentMediaTime() - start
            runningFade?.pages = Self.ease(time / 0.2)
            runningFade?.theme = Self.ease(time / 0.25)
            if time >= 0.25 { finishSpaceCreationFade() }
        }
    }

    func finishSpaceCreationFade() {
        fadeTicker.stop()
        runningFade = nil
        if model.features.spaces.creation != nil, pendingSpaceSelection == nil, pager.selectedPageID != .spaceCreation {
            pager.select(.spaceCreation, animated: false, notifying: false)
        }
    }

    static func ease(_ time: CGFloat) -> CGFloat {
        let t = min(max(time, 0), 1)
        return t * t * (3 - 2 * t)
    }
}

struct SpaceCreationFade {
    let panel: SpaceCreation?
    let themes: (from: WindowTheme, to: WindowTheme)
    var pages: CGFloat = 0
    var theme: CGFloat = 0
}
