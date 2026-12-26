import OdyApplication

@MainActor
final class ApplicationFeatures {
    let waitingNavigations = WaitingNavigations()
    let requests = PageRequestCenter()
    let profiles = ProfilesController()
}
