import Foundation
import IdentifiedCollections
import OdyDomain
import OdyIdentity

package struct TransferRequest: Hashable, Sendable, Codable {
    package let tab: TabID
    package let source: ContextID
    package let destination: ContextID
    package let container: ContainerKey
    package let index: Int?

    package init(tab: TabID, source: ContextID, destination: ContextID, container: ContainerKey, index: Int?) {
        self.tab = tab
        self.source = source
        self.destination = destination
        self.container = container
        self.index = index
    }
}

package struct TransferPlan: Hashable, Sendable {
    package let id: MoveID
    package let request: TransferRequest
    package let original: ClosedTab
    package let recreated: Tab
    package let startedAt: Date

    package func record(as role: TransferRecord.Role, in phase: TransferRecord.Phase) -> TransferRecord {
        TransferRecord(
            id: id, role: role, peer: role == .source ? request.destination.profile : request.source.profile,
            phase: phase, tab: recreated, destination: request.container, index: request.index,
            original: role == .source ? original.withoutSessions() : nil, startedAt: startedAt)
    }
}

extension Tab {
    package func recreated(as previous: Tab? = nil) -> Tab {
        let fresh = previous?.contents.ids.elements ?? contents.map { _ in ContentID.fresh() }
        let ids = Dictionary(uniqueKeysWithValues: zip(contents.ids, fresh))
        var copy = Tab(
            id: previous?.id ?? .fresh(), contents: [], layout: layout, customTitle: customTitle, icon: icon,
            createdAt: createdAt, viewedAt: viewedAt)
        for content in contents {
            guard let id = ids[content.id] else { continue }
            copy.contents.append(Content(id: id, address: content.address, title: content.title, mute: content.mute))
        }
        copy.layout?.proportions = Dictionary(
            uniqueKeysWithValues: (layout?.proportions ?? [:]).compactMap { entry in
                ids[entry.key].map { ($0, entry.value) }
            })
        return copy
    }

    var transferable: Tab {
        var copy = self
        copy.contents = IdentifiedArray(
            uniqueElements: contents.map {
                Content(id: $0.id, address: $0.address, title: $0.title, mute: $0.mute)
            })
        return copy
    }

    func withoutSessions() -> Tab {
        var copy = self
        for id in copy.contents.ids { copy.contents[id: id]?.session = nil }
        return copy
    }
}

extension ClosedTab {
    func withoutSessions() -> ClosedTab {
        ClosedTab(tab: tab.withoutSessions(), parent: parent, root: root, index: index, siblings: siblings)
    }
}
