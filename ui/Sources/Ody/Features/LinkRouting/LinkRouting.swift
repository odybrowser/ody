import Foundation

package enum LinkSourceTextMatchingStyle: Codable, CaseIterable, Hashable {
    case matches
    case contains
}

package struct LinkSourceComponent: Identifiable, Codable, Hashable {
    package enum ComponentType: Codable, Hashable {
        case urlMatch(LinkSourceTextMatchingStyle, String)
    }

    package var id = UUID()
    package var componentType = ComponentType.urlMatch(.contains, "")

    package init(id: UUID = UUID(), componentType: ComponentType = .urlMatch(.contains, "")) {
        self.id = id
        self.componentType = componentType
    }

    package func matches(_ url: URL) -> Bool {
        guard case .urlMatch(let style, let text) = componentType else { return false }
        let pattern = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pattern.isEmpty else { return false }
        switch style {
        case .contains:
            return url.absoluteString.localizedCaseInsensitiveContains(pattern)
        case .matches:
            let parsed = URLComponents(string: pattern)
            guard let candidate = parsed?.scheme == nil ? URLComponents(string: "https://" + pattern) : parsed,
                let host = candidate.host, let actual = URLComponents(url: url, resolvingAgainstBaseURL: true)
            else { return false }
            return host.lowercased() == actual.host?.lowercased() && Self.path(of: candidate) == Self.path(of: actual)
        }
    }

    private static func path(of address: URLComponents) -> String {
        let path = address.path.lowercased()
        return path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}

package enum LinkDestination: Codable, Hashable {
    package enum ProfileDestination: Codable, Hashable {
        case profile(UUID)
        case space(UUID)
        case mostRecent
    }

    case space(ProfileDestination)
    case littleArc(ProfileDestination)

    package var target: ProfileDestination {
        switch self {
        case .space(let destination), .littleArc(let destination): destination
        }
    }
}

package struct LinkMatchingRule: Identifiable, Codable, Hashable {
    package var id = UUID()
    package var sourceComponents = [LinkSourceComponent()]
    package var destination = LinkDestination.space(.mostRecent)

    package init(
        id: UUID = UUID(), sourceComponents: [LinkSourceComponent] = [LinkSourceComponent()],
        destination: LinkDestination = .space(.mostRecent)
    ) {
        self.id = id
        self.sourceComponents = sourceComponents
        self.destination = destination
    }

    package func matches(_ url: URL) -> Bool {
        sourceComponents.contains { $0.matches(url) }
    }
}

package struct StorableLinkRoutingState: Codable, Hashable {
    package var version = 1
    package var rules: [LinkMatchingRule] = []
    package var defaultDestination = LinkDestination.space(.mostRecent)

    package init() {}

    package func rule(for url: URL?) -> LinkMatchingRule? {
        guard let url, ["http", "https"].contains(url.scheme?.lowercased()) else { return nil }
        return rules.first { $0.matches(url) }
    }
}
