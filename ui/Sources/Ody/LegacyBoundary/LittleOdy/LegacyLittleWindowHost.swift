import ODK
import OdyApplication
import OdyDomain

@MainActor
final class LegacyLittleWindowHost: LittleWindowHost {
    private weak var model: WindowModel?
    let surroundings: CommandBarSurroundings
    let pageHosts: PageHosts

    init(model: WindowModel) {
        self.model = model
        surroundings = CommandBarSurroundings(model)
        pageHosts = model.pageHosts
    }

    var isPresented: Bool { model?.little?.isPresented == true }
    var opensFromMenu: Bool { model?.little?.session.entryPoint == .mainMenu }
    var profile: ProfileID? { (model?.little?.profile).map { ProfileID($0) } }

    var profileChoices: [ProfileEntry]? {
        guard let model, model.little?.shouldShowProfileIndicators == true else { return nil }
        return model.littleProfiles.map { ProfileEntry(id: ProfileID($0.id), name: $0.name) }
    }

    var downloads: [DownloadData] { model?.little?.downloads.downloads ?? [] }

    func switchProfile(to profile: ProfileID) {
        if let model { ProfileDialogUtils.confirmLittleSwitch(to: profile.rawValue, in: model) }
    }

    func openDownload(_ id: DownloadData.ID) { model?.openLittleDownload(id) }
    func closeDownload(_ id: DownloadData.ID) { model?.closeLittleDownload(id) }
}
