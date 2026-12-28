import ODK
import Observation

@MainActor
enum PageLoadEnd {
    static func follow(_ page: any Page, _ action: @escaping @MainActor () -> Void) {
        withObservationTracking {
            _ = page.isLoading
        } onChange: { [followed = FollowedPage(page)] in
            Task { @MainActor in
                guard let page = followed.page else { return }
                if page.isLoading { follow(page, action) } else { action() }
            }
        }
    }
}
