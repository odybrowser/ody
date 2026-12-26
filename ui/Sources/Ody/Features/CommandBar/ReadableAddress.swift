import Foundation

package enum ReadableAddress {
    package static func text(_ address: String) -> String {
        var text = Substring(address)
        if text.hasSuffix("?") { text.removeLast() }
        if text.hasSuffix("/") { text.removeLast() }
        if text.hasPrefix("https://") { text.removeFirst(8) } else if text.hasPrefix("http://") { text.removeFirst(7) }
        if text.hasPrefix("www.") { text.removeFirst(4) }
        return String(text)
    }

    package static func text(_ url: URL?) -> String { url.map { text($0.absoluteString) } ?? "" }

    package static func key(_ url: URL?) -> String { text(url).lowercased() }
}
