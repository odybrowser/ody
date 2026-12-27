import ODK
import OdyApplication
import OdyIdentity
import OdyProfiles

@MainActor
protocol LittleWindowHost: AnyObject {
    var isPresented: Bool { get }
    var opensFromMenu: Bool { get }
    var profile: ProfileID? { get }
    var profileChoices: [ProfileEntry]? { get }
    var downloads: [DownloadData] { get }
    var surroundings: CommandBarSurroundings { get }
    var pageHosts: PageHosts { get }

    func switchProfile(to profile: ProfileID)
    func openDownload(_ id: DownloadData.ID)
    func closeDownload(_ id: DownloadData.ID)
}
