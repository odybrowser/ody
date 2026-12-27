import Foundation
import OdyLinkRouting

package enum StatusTextTreatment {
    case regular, little, peek

    package func outcome(
        of text: String, _ flags: LinkModifiers, isLittleEnabled: Bool, isPeekEnabled: Bool
    ) -> LinkExplainedOutcome? {
        guard let url = URL(string: text) else { return nil }
        return switch self {
        case .regular:
            LinkExplainedOutcome.makeOnClick(
                url, flags, isLittleEnabled: isLittleEnabled, isPeekEnabled: isPeekEnabled)
        case .little: LinkExplainedOutcome.makeOnClickInLittle(url, flags)
        case .peek: LinkExplainedOutcome.makeOnClickInPeek(url, flags, isLittleEnabled: isLittleEnabled)
        }
    }
}

package struct StatusText: Equatable {
    package let text: String
    package let outcome: LinkExplainedOutcome?

    package init(text: String, outcome: LinkExplainedOutcome?) {
        self.text = text
        self.outcome = outcome
    }
}
