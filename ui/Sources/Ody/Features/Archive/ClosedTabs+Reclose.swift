import Foundation
import OdyDomain
import OdyIdentity

extension ClosedTabs {
    package typealias Reclosing = (
        [ContentID], ContextID, @escaping @MainActor (ContentID, ClosedPageSessionID) -> Void
    ) -> [ContentID: ClosedPageSessionID]

    func closeAgain(_ recloses: [Reclose], of group: CloseGroup) {
        let expecting = recloses.map { Expectation.contents($0.tab, $0.contents) }
        let tabs = recloses.map(\.tab)
        let pane = recloses.count == 1 ? recloses[0].pane : nil
        let edit: TabEdit = pane.map { .archiveContent($0, .manual, at: .now) } ?? .archive(tabs, .manual, at: .now)
        guard let store = try? store(group.context, showing: tabs),
            store.rejection(of: [.expect(expecting), edit]) == nil
        else { return }
        let id = UUID()
        let context = group.context
        let handles = reclose(pane.map { [$0] } ?? recloses.flatMap(\.contents), context) { [weak self] in
            self?.adopt($1, of: $0, into: id, in: context)
        }
        if let pane {
            _ = try? close(
                pane, in: context, named: group.name, handle: handles[pane], expecting: expecting, as: id)
        } else {
            _ = try? close(
                tabs, in: context, named: group.name, focused: group.focused, handles: handles,
                expecting: expecting, as: id)
        }
    }

    private func adopt(
        _ handle: ClosedPageSessionID, of content: ContentID, into id: CloseGroup.ID, in context: ContextID
    ) {
        guard let index = groups.firstIndex(where: { $0.id == id }),
            groups[index].items.contains(where: { $0.contents.contains(content) })
        else { return stage([content: handle], context) }
        groups[index].handles[content] = handle
    }
}
