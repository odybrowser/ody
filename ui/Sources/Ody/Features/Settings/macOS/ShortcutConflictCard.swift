import SwiftUI

struct ShortcutConflictCard: View {
    let binding: KeyBinding

    var body: some View {
        let names = binding.conflictingActions.map(\.name).sorted()
        let others =
            switch names.count {
            case ...1: ""
            case 2: " and one other action"
            default: " and \(names.count - 1) other actions"
            }
        let shortcut = binding.unvalidatedShortcut?.symbols.joined() ?? ""
        return Text("\(shortcut) is already in use by “\(names.first ?? "")”\(others)")
            .font(.system(size: 12, weight: .semibold))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(width: 241)
            .background(
                Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .shadow(color: .black.opacity(0.2), radius: 8, y: 2)
            .allowsHitTesting(false)
    }
}

struct ShortcutBadgeAnchors: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}
