import Foundation
import OdyApplication

extension CommandBar {
    var field: FieldText {
        if let acceptedText { return FieldText(string: acceptedText, selection: clamped(selection, to: acceptedText)) }
        return suggestedField
    }

    var suggestedField: FieldText {
        let typed = (text as NSString).length
        if showsPrefill, selectedKey == nil, let prefill = currentURL?.absoluteString {
            let all = NSRange(0..<(prefill as NSString).length)
            return FieldText(string: prefill, selection: edited ? clamped(selection, to: prefill) : all)
        }
        let index = selectedIndex
        if index > 0 { return field(for: rows[index], typed: typed) }
        if !suppressesInline, let completion = completion(of: rows.first) {
            let length = (completion as NSString).length
            return FieldText(string: text + completion, selection: NSRange(location: typed, length: length))
        }
        return FieldText(string: text, selection: clamped(selection, to: text))
    }

    func clamped(_ range: NSRange, to string: String) -> NSRange {
        let length = (string as NSString).length
        let location = min(range.location, length)
        return NSRange(location: location, length: min(range.length, length - location))
    }

    private func field(for row: Row, typed: Int) -> FieldText {
        if case .page(let page) = row.source {
            let address = page.url.absoluteString
            return FieldText(string: address, selection: NSRange(location: (address as NSString).length, length: 0))
        }
        guard case .match(let match) = row.source else {
            return FieldText(string: text, selection: NSRange(location: typed, length: 0))
        }
        if row.isNavigation {
            let length = (match.fillIntoEdit as NSString).length
            return FieldText(string: match.fillIntoEdit, selection: NSRange(location: length, length: 0))
        }
        let contents = match.contents as NSString
        let prefix = contents.range(of: text, options: [.anchored, .caseInsensitive])
        let rest = prefix.location == NSNotFound ? contents.length : NSMaxRange(prefix)
        return FieldText(string: match.contents, selection: NSRange(rest..<contents.length))
    }

    private func completion(of row: Row?) -> String? {
        switch row?.source {
        case .match(let match):
            guard answersText, match.allowedToBeDefault, !match.inlineAutocompletion.isEmpty else { return nil }
            return match.inlineAutocompletion
        case .tab(let tab):
            let address = ReadableAddress.text(tab.url)
            guard !text.isEmpty, address.count > text.count, address.lowercased().hasPrefix(text.lowercased())
            else { return nil }
            return String(address.dropFirst(text.count))
        case .page, .command, nil: return nil
        }
    }
}
