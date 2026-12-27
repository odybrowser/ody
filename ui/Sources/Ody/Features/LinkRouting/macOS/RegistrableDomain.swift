@preconcurrency import DomainParser
import Foundation
import OdyLinkRouting

enum RegistrableDomain {
    private static let parser = try? DomainParser(quickParsing: false)

    static func of(_ host: String) -> String? { parser?.parse(host: host)?.domain }
}

extension URL {
    func isKnownAuthFlowURL(from source: URL) -> Bool {
        KnownAuthFlow.isKnown(self, from: source, registrableDomain: RegistrableDomain.of)
    }
}
