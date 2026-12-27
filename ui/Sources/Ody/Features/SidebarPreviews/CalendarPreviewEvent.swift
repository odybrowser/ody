import Foundation

package struct CalendarPreviewEvent: Identifiable {
    package let account: String
    package let eventID: String
    package var id: [String] { [account, eventID] }
    package let title: String
    package let start: Date
    package let end: Date
    package let permalink: URL?
    package let call: URL?
    package let canAttend: Bool
    package let allDay: Bool

    package init(
        account: String, eventID: String, title: String, start: Date, end: Date, permalink: URL?, call: URL?,
        canAttend: Bool, allDay: Bool
    ) {
        self.account = account
        self.eventID = eventID
        self.title = title
        self.start = start
        self.end = end
        self.permalink = permalink
        self.call = call
        self.canAttend = canAttend
        self.allDay = allDay
    }

    package static func quickJoin(in events: [Self], at now: Date) -> Self? {
        events.filter {
            $0.canAttend && $0.call != nil && !$0.allDay && now <= $0.end && $0.start.timeIntervalSince(now) < 1_200
        }.min { abs($0.start.timeIntervalSince(now)) < abs($1.start.timeIntervalSince(now)) }
    }

    package static func isHTTPS(_ url: URL) -> Bool {
        url.scheme == "https" && url.host() != nil && url.user == nil && url.password == nil
    }

    package static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    package static func meetingLink(in text: String) -> URL? {
        detector?.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap(\.url).first { url in
            guard isHTTPS(url), let host = url.host()?.lowercased(), url.path.count > 1 else { return false }
            switch host {
            case "meet.google.com": return true
            case "teams.live.com": return url.path.hasPrefix("/meet/")
            case "teams.microsoft.com": return url.path.hasPrefix("/l/meetup-join/") || url.path.hasPrefix("/meet/")
            case "around.co": return url.path.hasPrefix("/r/")
            default: return host == "zoom.us" || host.hasSuffix(".zoom.us")
            }
        }
    }
}
