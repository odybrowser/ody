import OdyApplication
import SwiftUI

struct ToolbarAddressLabel: View {
    static let fullURLPreferenceKey = "toolbarShowFullURLsEnabledPreference"

    let url: URL?
    var placeholder = ""
    var hostWeight = Font.Weight.medium
    var color: Color?
    @AppStorage(ToolbarAddressLabel.fullURLPreferenceKey) private var showsFullURL = false
    @Environment(\.theme) private var theme

    var body: some View {
        let (host, remainder) = addressParts
        let addressText = color ?? theme.addressText
        let hostColor = url == nil ? theme.secondaryText : addressText
        let hostText = Text(host).font(.system(size: 13, weight: hostWeight)).foregroundStyle(hostColor)
        let remainderText = Text(remainder).font(.system(size: 13)).foregroundStyle(addressText.opacity(5.0 / 6))
        Text("\(hostText)\(remainderText)").lineLimit(1)
    }

    private var addressParts: (String, String) {
        guard let url else { return (placeholder, "") }
        guard showsFullURL, let components = URLComponents(url: url, resolvingAgainstBaseURL: true),
            let host = components.encodedHost, !host.isEmpty
        else { return (AddressLabel.text(url), "") }

        let scheme = components.scheme.map { $0.lowercased() == "https" ? "" : "\($0)://" } ?? ""
        let port = components.port.map { ":\($0)" } ?? ""
        let query = components.percentEncodedQuery.map { "?\($0)" } ?? ""
        let fragment = components.percentEncodedFragment.map { "#\($0)" } ?? ""
        return (scheme + host + port, components.percentEncodedPath + query + fragment)
    }
}
