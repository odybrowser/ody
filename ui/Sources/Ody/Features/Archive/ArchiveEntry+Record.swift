import Foundation
import OdyDomain
import OdyIdentity

extension ArchiveEntry {
    package init(_ record: ArchiveRecord) {
        let address = record.content.address
        let source: Source? =
            switch record.origin {
            case .space(let id): .space(id.rawValue)
            case .standalone: .standaloneSidebar
            case .little: .littleWindow
            case nil: nil
            }
        self.init(
            id: record.id.rawValue, title: record.title.isEmpty ? address?.host() ?? "Untitled" : record.title,
            address: address.map(Self.displayed) ?? "", archivedAt: record.archivedAt,
            reason: record.reason == .auto ? .auto : .manual, source: source)
    }

    private static func displayed(_ address: URL) -> String {
        var text = address.absoluteString
        if let scheme = address.scheme { text = String(text.dropFirst(scheme.count + 3)) }
        return text.hasSuffix("/") ? String(text.dropLast()) : text
    }
}
