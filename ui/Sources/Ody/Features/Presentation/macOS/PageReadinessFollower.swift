import ODK
import Observation
import OdyApplication
import OdyIdentity

@MainActor
enum PageReadinessFollower {
    static func follow(_ page: any Page, in book: PageReadinessBook) {
        let ready = withObservationTracking {
            page.isReadyToDisplay
        } onChange: { [followed = FollowedPage(page), weak book] in
            Task { @MainActor in
                if let page = followed.page, let book { follow(page, in: book) }
            }
        }
        book.receive(ready, from: PageID(page.id))
    }
}
