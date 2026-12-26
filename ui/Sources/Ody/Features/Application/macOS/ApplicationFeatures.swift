import OdyApplication

@MainActor
final class ApplicationFeatures {
    let waitingNavigations = WaitingNavigations()
    let requests = PageRequestCenter()
    let profiles = ProfilesController()
    let imports: ImportController
    let liveFolders: LiveFolderRefreshes
    let accounts: AccountPreviews

    init(imports: ImportController, liveFolders: LiveFolderRefreshes, accounts: AccountPreviews) {
        self.imports = imports
        self.liveFolders = liveFolders
        self.accounts = accounts
    }
}
