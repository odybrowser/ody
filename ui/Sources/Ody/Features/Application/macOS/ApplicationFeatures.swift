import OdyApplication
import OdyProfiles
import OdyUpdates

@MainActor
final class ApplicationFeatures {
    let waitingNavigations = WaitingNavigations()
    let requests = PageRequestCenter()
    let profiles = ProfilesController()
    let imports: ImportController
    let liveFolders: LiveFolderRefreshes
    let accounts: AccountPreviews
    let media = PictureInPicture()
    let captures: CaptureLibrary
    let updates = SoftwareUpdate(client: .live())
    let peekLinks = PeekLinkPreferences()

    init(
        imports: ImportController, liveFolders: LiveFolderRefreshes, accounts: AccountPreviews,
        captures: CaptureLibrary
    ) {
        self.imports = imports
        self.liveFolders = liveFolders
        self.accounts = accounts
        self.captures = captures
    }
}
