import Foundation

package struct KeptHosts {
    package let registrableDomain: (String) -> String?

    package init(registrableDomain: @escaping (String) -> String?) {
        self.registrableDomain = registrableDomain
    }

    package static func host(of url: URL?) -> String? {
        guard let url, ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
            var host = url.host()?.lowercased()
        else { return nil }
        if host.hasSuffix(".") { host.removeLast() }
        return host.isEmpty ? nil : host
    }

    package func entry(from text: String) -> String? {
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            .replacingOccurrences(of: "*.", with: "")
        guard !typed.isEmpty, !typed.contains(where: \.isWhitespace),
            let host = Self.host(of: URL(string: typed.contains("://") ? typed : "https://\(typed)")),
            Self.isPlain(host)
        else { return nil }
        return entry(for: host)
    }

    package func entry(for host: String) -> String {
        let bare = String(host.dropFirst(4))
        return host.hasPrefix("www.") && registrableDomain(bare) != nil ? bare : host
    }

    package func covers(_ entry: String, _ host: String) -> Bool {
        host == entry || (host.hasSuffix(".\(entry)") && registrableDomain(entry) != nil)
    }

    private static func isPlain(_ host: String) -> Bool {
        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        return !host.contains(":")
            ? labels.allSatisfy { label in
                !label.isEmpty && !label.hasPrefix("-") && !label.hasSuffix("-")
                    && label.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
            }
            : host.allSatisfy { $0.isHexDigit || $0 == ":" || $0 == "." }
    }
}
