import Foundation

enum FeedMarkup {
    static let sizeLimit = 4 * 1024 * 1024

    static func text(_ body: Data) -> String? {
        guard body.count <= sizeLimit else { return nil }
        var encoding = String.Encoding.utf8
        if body.starts(with: [0xFF, 0xFE]) || body.starts(with: [0xFE, 0xFF]) {
            encoding = .utf16
        } else if let name = String(decoding: body.prefix(256), as: UTF8.self)
            .firstMatch(of: /^\s*<\?xml[^>]*\sencoding\s*=\s*["']([A-Za-z0-9._:-]+)["']/)?.output.1
        {
            let known = CFStringConvertIANACharSetNameToEncoding(String(name) as CFString)
            guard known != kCFStringEncodingInvalidId else { return nil }
            encoding = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(known))
        }
        guard var text = String(data: body, encoding: encoding) else { return nil }
        if let declaration = text.firstMatch(of: /^[\s\u{FEFF}]*<\?xml[^>]*\?>/) {
            text.removeSubrange(declaration.range)
        }
        let start = text.first { !$0.isWhitespace && $0 != "\u{FEFF}" }
        guard start == "<", !text.contains("\0"), text.range(of: "<!ENTITY", options: .caseInsensitive) == nil
        else { return nil }
        return text
    }
}
