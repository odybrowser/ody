import Foundation

enum TextMatch {
    static func first(_ query: String, in text: String) -> (score: Double, position: Double)? {
        guard let first = text.range(of: query) else { return nil }
        let position = Double(text.distance(from: text.startIndex, to: first.lowerBound))
        if first.lowerBound == text.startIndex { return (2, position) }
        var search = first.lowerBound
        while let found = text.range(of: query, range: search..<text.endIndex) {
            let before = text[text.index(before: found.lowerBound)]
            if !(before.isLetter || before.isNumber) { return (1, position) }
            search = text.index(after: found.lowerBound)
        }
        return (0.5, position)
    }

    static func isSearchOperator(_ query: String) -> Bool {
        searchOperator.firstMatch(in: query, range: NSRange(query.startIndex..., in: query)) != nil
    }

    private static let searchOperator = try! NSRegularExpression(
        pattern: #"^(?!aaas?|about|acap|adiumxtra|af[ps]|aim|apt|arc|attachment|aw|beshare|bitcoin|bolo|callto|cap|"#
            + #"chrome(?:-extension)?|cid|coap|com-eventbrite-attendee|content|crid|cvs|data|dav|dict|"#
            + #"dlna-(?:playcontainer|playsingle)|dns|doi|dtn|dvb|ed2k|facetime|feed|file|finger|fish|ftp|geo|gg|git|"#
            + #"gizmoproject|go|gopher|gtalk|h323|hcp|https?|iax|icap|icon|im|imap|info|ipn|ipp|irc[6s]?|"#
            + #"iris(?:\.beep|\.lwz|\.xpc|\.xpcs)?|itms|jar|javascript|jms|keyparc|lastfm|ldaps?|localhost|magnet|"#
            + #"mailto|maps|market|message|mid|mms|ms-help|msnim|msrps?|mtqp|mumble|mupdate|mvn|news|nfs|nih?|nntp|"#
            + #"notes|oid|opaquelocktoken|palm|paparazzi|platform|pop|pres|proxy|psyc|query|res(?:ource)?|rmi|rsync|"#
            + #"rtmp|rtsp|secondlife|service|session|sftp|sgn|shttp|sieve|sips?|skype|sm[bs]|snmp|soap\.beeps?|soldat|"#
            + #"spotify|ssh|steam|svn|tag|teamspeak|tel(?:net)?|tftp|things|thismessage|tip|tn3270|tv|udp|unreal|urn|"#
            + #"ut2004|vemmi|ventrilo|view-source|webcal|wss?|wtai|wyciwyg|xcon(?:-userid)?|xfire|xmlrpc\.beeps?|"#
            + #"xmpp|xri|ymsgr|z39\.50[rs])\w+:\w+$"#)
}
