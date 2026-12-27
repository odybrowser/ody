import Foundation

package struct TopBarColorState {
    package struct Outcome {
        package let caches: Bool
        package let asksAgain: Bool
    }

    package private(set) var colorToDisplay: TopBarColorSample?
    package private(set) var lastUpdated = Date.distantPast
    package var requireConvergence = false
    private var currentColorSample: TopBarColorSample?
    private var numConvergenceAttempts = 0

    package init() {}

    package mutating func receive(_ color: TopBarColorSample, cached: TopBarColorSample?) -> Outcome {
        let limit = TopBarColorSample.convergenceDistance
        let converged = currentColorSample.map { $0.distance(to: color) <= limit } ?? false
        let differsFromCache = cached.map { $0.distance(to: color) > limit } ?? true
        var asksAgain = false
        var caches = false
        if requireConvergence, !converged, differsFromCache {
            asksAgain = numConvergenceAttempts <= 3
            if asksAgain { numConvergenceAttempts += 1 }
        } else {
            caches = true
            numConvergenceAttempts = 0
            requireConvergence = true
        }
        colorToDisplay = color
        currentColorSample = color
        lastUpdated = .now
        return Outcome(caches: caches, asksAgain: asksAgain)
    }
}
