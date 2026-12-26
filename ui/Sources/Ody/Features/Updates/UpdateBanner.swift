package enum UpdateBanner: Equatable, Sendable {
    case updateAvailableV2(UpdateAvailableV2State)
    case updateSummary(UpdateSummaryState)

    package struct UpdateSummaryState: Equatable, Sendable {
        package var title: String
        package var narrowTitle: String
        package var actionTitle: String
    }

    package struct UpdateAvailableV2State: Equatable, Sendable {
        package var title: String
        package var primaryButtonTitle: String
        package var autoUpdateEnabled: Bool
        package var autoUpdateFeatureEnabled: Bool
    }
}

extension UpdateState {
    package func banner(appName: String, showsSummary: Bool, automatic: Bool) -> UpdateBanner? {
        guard availableUpdate != nil else {
            return showsSummary
                ? .updateSummary(
                    .init(title: "Update Complete!", narrowTitle: "Updated!", actionTitle: "See What's New")) : nil
        }
        return .updateAvailableV2(
            .init(
                title: "New \(appName) Version Available",
                primaryButtonTitle: isReadyToInstall ? "Restart and Update" : "Download Update",
                autoUpdateEnabled: automatic, autoUpdateFeatureEnabled: true))
    }
}
