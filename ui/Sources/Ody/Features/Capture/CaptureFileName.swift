import Foundation

package enum CaptureFileName {
    package static func base(for title: String) -> String {
        String(
            title.replacingOccurrences(of: #"[^a-zA-Z0-9\-_ ]"#, with: "_", options: .regularExpression)
                .prefix(80))
    }

    package static func unused(_ name: String, at date: Date, isTaken: (String) -> Bool) -> String {
        guard isTaken(name) else { return name }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "'·' h.mma '·' MM-dd"
        formatter.amSymbol = "am"
        formatter.pmSymbol = "pm"
        let dated = "\(name) \(formatter.string(from: date))"
        guard isTaken(dated) else { return dated }
        return (1...).lazy.map { "\(dated) (\($0))" }.first { !isTaken($0) } ?? dated
    }
}
