import Foundation

extension URL {
    /// Arc's link to a quote, built as its app does and not by Chromium's generator: the whole text up to ten
    /// words, else its first and last five, in place of the URL's own fragment.
    func withTextFragment(quoting text: String) -> URL? {
        let words = text.components(separatedBy: .whitespaces)
        let parts = words.count <= 10 ? [text] : [words.prefix(5), words.suffix(5)].map { $0.joined(separator: " ") }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_.!~*()"))
        let joined = parts.compactMap { $0.addingPercentEncoding(withAllowedCharacters: allowed) }
            .joined(separator: ",")
        guard !joined.isEmpty, var components = URLComponents(url: self, resolvingAgainstBaseURL: false) else {
            return nil
        }
        components.fragment = nil
        return components.url.flatMap { URL(string: $0.absoluteString + "#:~:text=" + joined) }
    }
}
