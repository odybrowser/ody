import ODK
import OdyApplication
import OdyIdentity

@MainActor
final class StoreAutoArchiveHost: AutoArchiveHost {
    private unowned let app: ApplicationScope

    init(app: ApplicationScope) {
        self.app = app
    }

    var presented: Set<ContentID> { Set(app.windows.all.flatMap(\.selection.presented)) }

    func isLive(_ content: ContentID, in context: ContextID) -> Bool {
        app.runtime.page(of: ContentKey(context: context, content: content)) != nil
    }

    func close(_ contents: [ContentID], in context: ContextID, finish: @escaping @MainActor (ClosingResult) -> Void) {
        app.runtime.close(contents, in: context, finish: finish)
    }

    func archiveLittleWindows(where isIdle: ([LittleIdleTab]) -> Bool) {
        for window in app.windows.all where window.kind == .little {
            guard let space = window.records.ownSpace else { continue }
            let tabs = window.records.contents(in: space).map { content in
                let page = window.pages.contents[content]
                return LittleIdleTab(
                    lastActive: window.state.activeAt(content), isLive: page != nil,
                    isInUse: page.map { $0.isAudible || $0.isCameraOn || $0.isMicrophoneOn } ?? false)
            }
            if isIdle(tabs) { window.archiveLittlePages() }
        }
    }
}
