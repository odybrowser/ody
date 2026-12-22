import SwiftUI

/// Arc's `SidebarBanner`, with the two banners Ody has.
enum SidebarBanner {
    enum Content: Equatable {
        case updateAvailableV2(UpdateAvailableV2State)
        case updateSummary(UpdateSummaryState)
    }

    struct UpdateSummaryState: Equatable {
        var title: String
        var narrowTitle: String
        var actionTitle: String
    }

    struct UpdateAvailableV2State: Equatable {
        var title: String
        var primaryButtonTitle: String
        var autoUpdateEnabled: Bool
        var autoUpdateFeatureEnabled: Bool
    }
}

struct SidebarBannerView: View {
    let softwareUpdate: SoftwareUpdate
    let openWhatsNew: () -> Void

    var body: some View {
        switch softwareUpdate.sidebarBanner {
        case .updateAvailableV2(let state):
            UpdateAvailableBanner(
                state: state, primaryAction: { softwareUpdate.performUpdate(.manual) },
                toggleAutoUpdateAction: { softwareUpdate.shouldAutomaticallyUpdate.toggle() })
        case .updateSummary(let state):
            // Ody's own: the click that opens the notes dismisses the banner too, where Arc's stays.
            UpdateSummaryBanner(
                state: state,
                primaryAction: {
                    softwareUpdate.dismissUpdateSummary()
                    openWhatsNew()
                }, dismissAction: softwareUpdate.dismissUpdateSummary)
        case nil: EmptyView()
        }
    }
}
