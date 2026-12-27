import AppKit
import Observation
import OdyApplication
import OdyDomain
import SwiftUI

extension WindowLayoutController {
    var spaceTheme: WindowTheme {
        if model.librarySection == .spaces, homeOrder != nil, let beside = model.spaceIDs.dropFirst(leadingSpace).first
        {
            return model.features.spaces.theme(of: SpaceID(beside))
        }
        return theme(of: .space(model.selectedSpaceID))
    }

    func spaceCreationTheme(_ creation: SpaceCreation?) -> WindowTheme {
        creation.flatMap { $0.styleEditor.theme(using: AppKitThemeColors()) } ?? .default
    }

    var spaceCreationFade: SpaceCreationFade? {
        if let runningFade { return runningFade }
        if model.features.spaces.creation != nil, laidOutSpaceCreation == nil, !spaceCreationSwiped {
            return SpaceCreationFade(
                panel: nil,
                themes: (theme(of: .space(model.selectedSpaceID)), spaceCreationTheme(model.features.spaces.creation)))
        }
        if model.features.spaces.creation == nil, let panel = laidOutSpaceCreation, panel.phase == .editing,
            pager.selectedPageID == .spaceCreation
        {
            return SpaceCreationFade(
                panel: panel, themes: (spaceCreationTheme(panel), theme(of: .space(model.selectedSpaceID))))
        }
        return nil
    }

    var addressFieldShift: CGFloat? {
        if spaceCreationFade != nil { return 0 }
        guard model.features.spaces.creation != nil, spaceCreationSwiped,
            let index = model.features.spaces.creationIndex
        else { return nil }
        let beside = sidebarPage <= CGFloat(index) ? index - 1 : index + 1
        return (CGFloat(beside) - sidebarPage) * sidebarWidth
    }

    var chromeTheme: WindowTheme {
        if let fade = spaceCreationFade { return fade.theme < 0.5 ? fade.themes.from : fade.themes.to }
        guard model.features.spaces.creation != nil else { return spaceTheme }
        let pages = sidebarPages
        guard spaceCreationSwiped, !pages.isEmpty else { return spaceCreationTheme(model.features.spaces.creation) }
        return theme(of: pages[min(max(Int(sidebarPage.rounded()), 0), pages.count - 1)])
    }

    func theme(of page: WindowLayoutPage) -> WindowTheme {
        switch page {
        case .space(let id): model.holdsSpace(id) ? model.features.spaces.theme(of: SpaceID(id)) : .default
        case .spaceCreation: spaceCreationTheme(model.features.spaces.creation)
        case .home: .default
        }
    }

    var backgroundThemes: (base: WindowTheme, blend: (theme: WindowTheme, progress: CGFloat)?) {
        if let fade = spaceCreationFade { return (fade.themes.from, (fade.themes.to, fade.theme)) }
        if libraryProgress > 0, model.librarySection != nil || !pager.isTracking { return (spaceTheme, nil) }
        return spaceThemes
    }

    var spaceThemes: (base: WindowTheme, blend: (theme: WindowTheme, progress: CGFloat)?) {
        let pages = sidebarPages
        guard let restingSpaceID, !pages.isEmpty else { return (spaceTheme, nil) }
        let themes = pages.map(theme(of:))
        let last = pages.count - 1
        let page = min(max(sidebarPage, 0), CGFloat(last))
        let from: Int
        let to: Int
        if !pager.isTracking, restingSpaceID != model.selectedSpaceID,
            let source = pages.firstIndex(of: .space(restingSpaceID)),
            let destination = pages.firstIndex(of: .space(model.selectedSpaceID))
        {
            from = source
            to = destination
        } else {
            from = Int(page.rounded(.down))
            to = min(from + 1, last)
        }
        guard from != to else { return (themes[from], nil) }
        let progress = (page - CGFloat(from)) / CGFloat(to - from)
        if progress <= 0 { return (themes[from], nil) }
        if progress >= 1 { return (themes[to], nil) }
        return (themes[from], (themes[to], progress))
    }

    func observeWindowAppearance() {
        withObservationTracking {
            updateWindowAppearance()
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeWindowAppearance() }
        }
    }

    func updateWindowAppearance() {
        guard let window = view.window else { return }
        let app = NSApplication.shared
        let appearance =
            chromeTheme.windowAppearance.flatMap { NSAppearance(named: $0.resolved(against: app.effectiveAppearance)) }
            ?? app.appearance
        if window.appearance?.name != appearance?.name { window.appearance = appearance }
    }
}

extension WindowLayoutController: ToolTipOwner {
    var toolTipTheme: WindowTheme { chromeTheme }
}
