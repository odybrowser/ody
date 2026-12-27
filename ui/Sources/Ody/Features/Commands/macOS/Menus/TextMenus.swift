import AppKit

@MainActor
struct TextMenus: MenuBuilding {
    func add(to edit: NSMenu) {
        let spelling = submenu("Spelling and Grammar", in: edit)
        spelling.addItem(item("Show Spelling and Grammar", #selector(NSText.showGuessPanel(_:)), key: ":"))
        spelling.addItem(item("Check Document Now", #selector(NSText.checkSpelling(_:)), key: ";"))
        spelling.addItem(.separator())
        spelling.addItem(
            item("Check Spelling While Typing", #selector(NSTextView.toggleContinuousSpellChecking(_:))))
        spelling.addItem(item("Check Grammar With Spelling", #selector(NSTextView.toggleGrammarChecking(_:))))
        spelling.addItem(
            item("Correct Spelling Automatically", #selector(NSTextView.toggleAutomaticSpellingCorrection(_:))))
        let substitutions = submenu("Substitutions", in: edit)
        substitutions.addItem(item("Show Substitutions", #selector(NSTextView.orderFrontSubstitutionsPanel(_:))))
        substitutions.addItem(.separator())
        substitutions.addItem(item("Smart Copy/Paste", #selector(NSTextView.toggleSmartInsertDelete(_:))))
        substitutions.addItem(item("Smart Quotes", #selector(NSTextView.toggleAutomaticQuoteSubstitution(_:))))
        substitutions.addItem(item("Smart Dashes", #selector(NSTextView.toggleAutomaticDashSubstitution(_:))))
        substitutions.addItem(item("Smart Links", #selector(NSTextView.toggleAutomaticLinkDetection(_:))))
        substitutions.addItem(item("Data Detectors", #selector(NSTextView.toggleAutomaticDataDetection(_:))))
        substitutions.addItem(item("Text Replacement", #selector(NSTextView.toggleAutomaticTextReplacement(_:))))
        let transformations = submenu("Transformations", in: edit)
        transformations.addItem(item("Make Upper Case", #selector(NSResponder.uppercaseWord(_:))))
        transformations.addItem(item("Make Lower Case", #selector(NSResponder.lowercaseWord(_:))))
        transformations.addItem(item("Capitalize", #selector(NSResponder.capitalizeWord(_:))))
        let speech = submenu("Speech", in: edit)
        speech.addItem(item("Start Speaking", #selector(NSTextView.startSpeaking(_:))))
        speech.addItem(item("Stop Speaking", #selector(NSTextView.stopSpeaking(_:))))
        let font = submenu("Font", in: submenu("Format", in: edit))
        let bold = item("Bold", #selector(NSFontManager.addFontTrait(_:)), key: "b")
        bold.tag = Int(NSFontTraitMask.boldFontMask.rawValue)
        let italic = item("Italic", #selector(NSFontManager.addFontTrait(_:)), key: "i")
        italic.tag = Int(NSFontTraitMask.italicFontMask.rawValue)
        for trait in [bold, italic] {
            trait.target = NSFontManager.shared
            font.addItem(trait)
        }
        font.addItem(item("Underline", #selector(NSText.underline(_:)), key: "u"))
    }
}
