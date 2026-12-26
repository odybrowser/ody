import AppKit
import Foundation
import OdyApplication
import OdyDomain

extension WindowModel {
    var littleDestinationSpace: SidebarSpace? {
        features.little.destination.flatMap { state.space($0.rawValue) }
    }

    var littleProfiles: [ProfileState] {
        profiles.filter { profile in state.spaces.contains { $0.profileID == profile.id } }
    }

    var littleShownPage: LittleShownPage? {
        guard let page, let tab = selectedTab, let little else { return nil }
        return LittleShownPage(
            entryURL: little.session.entryPoint.url, pageURL: page.url, canGoBack: page.canGoBack,
            wasOpenedByATab: tab.openerID.flatMap { state.tree.tab($0) } != nil)
    }
}
