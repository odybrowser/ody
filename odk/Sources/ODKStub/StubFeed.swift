import Foundation
import ODK

enum StubFeed {
    static func document(at url: URL) -> ProfileDocument? {
        let name = url.lastPathComponent.lowercased()
        guard let host = url.host, host != "github.com" || name.hasSuffix(".atom"),
            ["atom", "rss", "xml"].contains(url.pathExtension.lowercased()) || name == "feed"
        else { return nil }
        let site = "https://\(host)"
        let dates = (0..<12).map { Date.now.addingTimeInterval(-Double($0) * 5400) }
        let body: String
        if url.pathExtension.lowercased() == "atom" {
            let entries = dates.enumerated().map { index, date in
                """
                <entry><id>tag:\(host),2027:post/\(index)</id><title>Post \(index + 1) from \(host)</title>
                <updated>\(date.ISO8601Format())</updated>
                <link rel="alternate" type="text/html" href="\(site)/posts/\(index + 1)"/></entry>
                """
            }.joined()
            body = """
                <?xml version="1.0" encoding="UTF-8"?>
                <feed xmlns="http://www.w3.org/2005/Atom"><title>\(host) posts</title>
                <link rel="alternate" type="text/html" href="\(site)/"/>\(entries)</feed>
                """
        } else {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(identifier: "UTC")
            formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
            let items = dates.enumerated().map { index, date in
                """
                <item><title>Story \(index + 1) from \(host)</title><link>\(site)/stories/\(index + 1)</link>
                <guid isPermaLink="false">story-\(index + 1)</guid><pubDate>\(formatter.string(from: date))</pubDate></item>
                """
            }.joined()
            body = """
                <?xml version="1.0" encoding="UTF-8"?>
                <rss version="2.0"><channel><title>\(host) stories</title><link>\(site)/</link>\(items)</channel></rss>
                """
        }
        return ProfileDocument(url: url, status: 200, body: Data(body.utf8))
    }

    static func issues(at url: URL) -> ProfileDocument {
        func row(_ repository: String, _ number: Int, _ title: String, by author: String) -> String {
            #"{"itemType":"ISSUE","issue":{"number":\#(number),"title":"\#(title)","#
                + #""repoNameWithOwner":"\#(repository)","author":{"login":"\#(author)"}}}"#
        }
        let query = url.query(percentEncoded: false) ?? ""
        var rows: [String] = []
        if query.contains("assignee:@me") {
            rows.append(row("example/project", 11, "Sidebar loses its width", by: "octocat"))
            rows.append(row("example/team", 12, "Plan the next release", by: "hubot"))
        }
        if query.contains("author:@me") {
            rows.append(row("example/project", 13, "Document the tab strip", by: "example"))
        }
        let html = """
            <html><head><meta name="octolytics-actor-login" content="example"></head>
            <body><script type="application/json">{"payload":{"issuesDashboardContentRoute":{
            "results":[\(rows.joined(separator: ","))],
            "pageInfo":{"currentPage":1,"totalPages":1}}}}</script></body></html>
            """
        return ProfileDocument(url: url, status: 200, body: Data(html.utf8))
    }
}
