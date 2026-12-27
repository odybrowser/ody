import SwiftUI

struct PreferencesPaneSection<Content: View>: View {
    var fill = PaneColor.section
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }.background(PreferencesPaneSectionBackground(fill: fill))
    }
}

struct PreferencesPaneSectionBackground: View {
    var fill = PaneColor.section

    var body: some View {
        RoundedRectangle(cornerRadius: 6).fill(fill)
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(nsColor: .separatorColor)))
    }
}

struct PreferenceRow<Label: View, Control: View>: View {
    var height: CGFloat = 42
    @ViewBuilder let label: Label
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 0) {
            label
            Spacer(minLength: 0)
            control
        }
        .padding(.horizontal, 10)
        .frame(height: height)
    }
}

extension View {
    func preferencePopup() -> some View { labelsHidden().frame(width: 150).frame(width: 180) }
}

struct PreferenceRowDivider: View {
    var body: some View { Divider().padding(.horizontal, 10) }
}
