import AppKit
import ODK
import OdyApplication
import OdyDomain
import SwiftUI

extension View {
    func findInPage(_ find: FindController, on page: (any Page)?, hasTopBar: Bool) -> some View {
        let target = page.map(PageNavigationTarget.init)
        return overlay(alignment: .topTrailing) {
            if let target, let session = find.session(on: target) {
                FindInPageView(find: find, target: target, session: session)
                    .frame(maxWidth: 300)
                    .padding([.leading, .trailing], 10)
                    .padding(.top, hasTopBar ? 50 : 10)
            }
        }
        .onChange(of: page.map { PageAddress(id: $0.id, url: $0.url) }) { old, new in
            if let target, old?.id == new?.id { find.dismiss(on: target, returningKeyboard: false) }
        }
    }
}

private struct PageAddress: Equatable {
    let id: UUID
    let url: URL?
}

private struct FindInPageView: View {
    let find: FindController
    let target: PageNavigationTarget
    let session: FindSession
    @Environment(\.windowColorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        HStack(spacing: 0) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14))
                .foregroundStyle(inputText.opacity(0.6))
                .frame(width: 28, height: 28)
                .padding(.trailing, 1)
            FindInPageField(
                text: session.text, focuses: session.focusesField,
                textColor: dark
                    ? NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.8)
                    : NSColor(displayP3Red: 0.055, green: 0.059, blue: 0.063, alpha: 0.9),
                onChange: { find.update($0, on: target) },
                onNext: { find.next(forward: $0, on: target) },
                onDismiss: { find.dismiss(on: target) },
                onFocus: { find.fieldFocused(on: target.page) }
            )
            .frame(height: 18)
            .accessibilityIdentifier("findInPageTextField")
            if !session.text.isEmpty, let matches = session.matches, matches.count >= 0 {
                if matches.count == 0 {
                    Text("Not Found")
                        .font(.system(size: 12).smallCaps())
                        .foregroundStyle(Color(nsColor: NSColor(displayP3Red: 0.788, green: 0.2, blue: 0.2, alpha: 1)))
                        .padding(.horizontal, 4)
                        .accessibilityIdentifier("findInPageMatchesTextBlock")
                } else {
                    Text("\(max(0, matches.active))/\(matches.count)")
                        .font(.system(size: 12).smallCaps())
                        .monospacedDigit()
                        .foregroundStyle(inputText)
                        .padding(.trailing, 4)
                        .accessibilityIdentifier("findInPageMatchesTextBlock")
                    button("arrow.up", id: "findInPagePreviousButton") { find.next(forward: false, on: target) }
                    button("arrow.down", id: "findInPageNextButton") { find.next(forward: true, on: target) }
                }
                Rectangle()
                    .fill(Color(nsColor: NSColor(displayP3Red: 0, green: 0, blue: 0, alpha: 0.1)))
                    .frame(width: 1)
                    .padding(.vertical, 7)
                    .padding(.leading, 3.5)
                    .padding(.trailing, 1.5)
            }
            button("xmark", id: "findInPageCloseButton") { find.dismiss(on: target) }
                .padding(.trailing, 3)
        }
        .padding(.leading, 2)
        .frame(height: 32)
        .background {
            let shape = RoundedRectangle(cornerRadius: 5)
            ZStack {
                ShadowView(
                    shape: shape,
                    color: Color(
                        nsColor: NSColor(displayP3Red: 0.082, green: 0.110, blue: 0.196, alpha: dark ? 0.8 : 0.3)),
                    radius: 5, y: 3)
                shape.fill(
                    Color(
                        nsColor: dark
                            ? NSColor(displayP3Red: 0.082, green: 0.110, blue: 0.188, alpha: 1)
                            : NSColor(displayP3Red: 0.980, green: 0.984, blue: 1, alpha: 1)))
                shape.strokeBorder(
                    Color(nsColor: NSColor(displayP3Red: 0, green: 0, blue: 0, alpha: 0.1)), lineWidth: 1)
            }
        }
        .environment(\.colorScheme, scheme)
    }

    private var inputText: Color {
        Color(
            nsColor: scheme == .dark
                ? NSColor(displayP3Red: 0.98, green: 0.984, blue: 1, alpha: 0.9)
                : NSColor(displayP3Red: 0.055, green: 0.059, blue: 0.063, alpha: 0.8))
    }

    private func button(_ symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(inputText)
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}
