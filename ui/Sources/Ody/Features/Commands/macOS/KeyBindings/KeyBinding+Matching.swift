import AppKit

extension Collection where Element == KeyBinding {
    func matching(_ query: String) -> [KeyBinding] {
        let query = query.lowercased().trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return Array(self) }
        let parsed = Self.parseShortcut(query)
        return filter { binding in
            if binding.action.name.lowercased().contains(query) { return true }
            guard let parsed, let shortcut = binding.unvalidatedShortcut else { return false }
            return shortcut.modifiers.isSuperset(of: parsed.modifiers)
                && (parsed.key == nil || parsed.key == shortcut.keyEquivalent)
        }
    }

    private static func parseShortcut(_ query: String) -> (modifiers: NSEvent.ModifierFlags, key: String?)? {
        let modifierNames: [String: NSEvent.ModifierFlags] = [
            "command": .command, "cmd": .command, "⌘": .command, "control": .control, "ctrl": .control,
            "⌃": .control, "option": .option, "opt": .option, "alt": .option, "⌥": .option, "shift": .shift,
            "⇧": .shift,
        ]
        let keyNames = [
            "tab": "\t", "space": " ", "return": "\r", "enter": "\r", "escape": "\u{1B}", "esc": "\u{1B}",
            "delete": "\u{8}", "up": "\u{F700}", "down": "\u{F701}", "left": "\u{F702}", "right": "\u{F703}",
        ]
        var modifiers: NSEvent.ModifierFlags = []
        var key: String?
        var tokens = query.split(whereSeparator: { " -+".contains($0) }).map(String.init)
        tokens = tokens.flatMap { token -> [String] in
            let symbols = token.prefix { modifierNames[String($0)] != nil }
            return symbols.map(String.init)
                + (symbols.count < token.count ? [String(token.dropFirst(symbols.count))] : [])
        }
        for token in tokens {
            if let modifier = modifierNames[token] {
                modifiers.insert(modifier)
            } else if key == nil, token.count == 1 || keyNames[token] != nil || token.wholeMatch(of: /f\d{1,2}/) != nil
            {
                let name =
                    keyNames[token]
                    ?? (token.count == 1 ? token : String(UnicodeScalar(0xF703 + (Int(token.dropFirst()) ?? 1))!))
                key = ARCKeyboardShortcut(key: name, modifiers: []).keyEquivalent
            } else {
                return nil
            }
        }
        return (modifiers, key)
    }
}
