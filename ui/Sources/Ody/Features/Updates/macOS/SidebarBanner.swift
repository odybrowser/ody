import OdyApplication
import SwiftUI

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
