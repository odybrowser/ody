import Foundation
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class WindowFront {
    var covers: () -> Bool = { false }
    private let records: WindowRecords
    private let selection: WindowSelection
    private let pages: WindowPages
    private let peeks: WindowPeeks
    private let library: WindowLibrary

    init(
        records: WindowRecords, selection: WindowSelection, pages: WindowPages, peeks: WindowPeeks,
        library: WindowLibrary
    ) {
        self.records = records
        self.selection = selection
        self.pages = pages
        self.peeks = peeks
        self.library = library
    }

    var page: (any Page)? { peeks.front ?? pages.shown }

    var address: URL? { page?.url ?? selection.current.flatMap { records.content($0)?.address } }

    var shownContext: ContextID? { records.context(of: selection.shownSpace) }

    var context: ContextID? { selection.current.flatMap { records.key(of: $0)?.context } ?? shownContext }

    var browserContext: (any BrowserContext)? { context.map(pages.runtime.engine.context) }

    var browser: (any Browser)? { context.flatMap { pages.browsers[$0] } }

    var coversWindow: Bool { covers() || (peeks.front != nil && library.showsArchive) }

    var preventsClosing: Bool {
        pages.all.contains { !$0.tabTraits.isDisjoint(with: TabTrait.traitsPreventingClosing) }
    }

    var developerAddress: URL? {
        guard records.kind != .little, peeks.front == nil,
            selection.current.flatMap(pages.placeholder(for:)) == nil,
            let url = pages.shown?.url, let host = url.host(), !host.isEmpty
        else { return nil }
        return url
    }

    func isInSight(_ page: UUID) -> Bool {
        peeks.front?.id == page || pages.presented.contains { $0.id == page }
    }
}
