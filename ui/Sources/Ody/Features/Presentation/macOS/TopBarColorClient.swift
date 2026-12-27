import AppKit
import ODK
import Observation
import OdyApplication

@MainActor
@Observable
final class TopBarColorClient {
    private struct TrackedPage {
        weak var page: (any Page)?
    }

    private var states: [UUID: TopBarColorState] = [:]
    @ObservationIgnored private var tracked: [AnyHashable: TrackedPage] = [:]
    @ObservationIgnored private var watched: Set<UUID> = []
    @ObservationIgnored private var cache: TopBarColorCache
    @ObservationIgnored private var pendingSave: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        cache = TopBarColorCache(defaults: defaults)
    }

    func appliedColor(for page: any Page) -> NSColor? {
        states[page.id]?.colorToDisplay.map { color($0, on: page) }
    }

    func cachedColor(for page: any Page) -> NSColor? {
        page.url.flatMap { cache.color(for: $0) }.map { color($0, on: page) }
    }

    private func color(_ sample: TopBarColorSample, on page: any Page) -> NSColor {
        NSColor(
            colorSpace: page.view.window?.colorSpace ?? NSScreen.main?.colorSpace ?? .sRGB,
            components: [sample.red, sample.green, sample.blue, 1], count: 4)
    }

    func setTrackedPage(_ page: (any Page)?, for owner: AnyHashable) {
        let wasTracked = page.map { isTracking($0.id) } ?? true
        tracked[owner] = page.map { TrackedPage(page: $0) }
        guard let page, !wasTracked else { return }
        if watched.insert(page.id).inserted { watch(page, loadsDocument: false) }
        if Date.now.timeIntervalSince(states[page.id]?.lastUpdated ?? .distantPast) >= 1800 {
            requestHeaderColorUpdate(for: page.id, requireConvergence: false, delay: .milliseconds(250))
        }
    }

    func requestHeaderColorUpdate(for pageID: UUID, requireConvergence: Bool, delay: Duration) {
        guard isTracking(pageID) else { return }
        states[pageID, default: TopBarColorState()].requireConvergence = requireConvergence
        requestThumbnail(of: pageID, after: delay)
    }

    func process(thumbnail: NSImage, ofPage pageID: UUID, at url: URL?) {
        guard isTracking(pageID), let cgImage = thumbnail.cgImage(forProposedRect: nil, context: nil, hints: nil),
            let pixel = NSBitmapImageRep(cgImage: cgImage).colorAt(x: Int(thumbnail.size.width) - 1, y: 1),
            pixel.numberOfComponents >= 3
        else { return }
        var components = [CGFloat](repeating: 0, count: pixel.numberOfComponents)
        pixel.getComponents(&components)
        processHeaderColorUpdate(
            color: TopBarColorSample(red: components[0], green: components[1], blue: components[2]), for: pageID,
            at: url)
    }

    private func processHeaderColorUpdate(color: TopBarColorSample, for pageID: UUID, at url: URL?) {
        var state = states[pageID] ?? TopBarColorState()
        let outcome = state.receive(color, cached: url.flatMap { cache.color(for: $0) })
        if outcome.caches, let url {
            cache.store(color, for: url)
            scheduleSave()
        }
        states[pageID] = state
        if outcome.asksAgain {
            requestHeaderColorUpdate(for: pageID, requireConvergence: true, delay: .milliseconds(400))
        }
    }

    private func trackedPage(_ pageID: UUID) -> (any Page)? {
        tracked.values.lazy.compactMap(\.page).first { $0.id == pageID }
    }

    private func isTracking(_ pageID: UUID) -> Bool { trackedPage(pageID) != nil }

    private func requestThumbnail(of pageID: UUID, after delay: Duration) {
        Task { [weak self] in
            try? await Task.sleep(for: delay)
            self?.trackedPage(pageID)?.requestThumbnail()
        }
    }

    private func watch(_ page: any Page, loadsDocument: Bool) {
        let pageID = page.id
        withObservationTracking {
            _ = page.navigationResult
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard let page = trackedPage(pageID) else {
                    watched.remove(pageID)
                    return
                }
                if page.navigationResult == nil {
                    watch(page, loadsDocument: page.isLoading)
                } else {
                    requestThumbnail(of: pageID, after: loadsDocument ? .milliseconds(200) : .seconds(1))
                    watch(page, loadsDocument: false)
                }
            }
        }
    }

    private func scheduleSave() {
        guard pendingSave == nil else { return }
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            self?.pendingSave = nil
            self?.cache.save()
        }
    }
}
