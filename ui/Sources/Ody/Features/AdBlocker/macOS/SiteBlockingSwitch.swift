import ODK
import OdyAdBlocker
import OdyDialogs

@MainActor
struct SiteBlockingSwitch {
    let blocker: AdBlocker
    let requests: PageRequestCenter

    func set(_ blocking: Bool, on page: any Page, cancelled: @escaping @MainActor () -> Void = {}) {
        guard let url = page.url else { return }
        blocker.setExcluded(!blocking, for: url)
        let prompt = ReloadPrompt(
            title: SiteBlockingReload.title, message: SiteBlockingReload.message(blocking: blocking),
            accept: SiteBlockingReload.accept
        ) { [blocker] in
            blocker.setExcluded(blocking, for: url)
            cancelled()
        }
        requests.reload(page, asking: prompt)
    }
}
