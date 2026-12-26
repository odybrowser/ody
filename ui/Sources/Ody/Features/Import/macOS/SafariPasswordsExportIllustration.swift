import AppKit
import ODK
import SwiftUI
import UniformTypeIdentifiers

struct SafariPasswordsExportIllustration: View {
    private static let faint = ImportColor.cardText.opacity(0.22)
    private static let panel = RoundedRectangle(cornerRadius: 10)
    private static let toolbar = [
        "gearshape", "square.on.square", "rectangle.and.pencil.and.ellipsis", "key.fill", "magnifyingglass", "lock",
        "hand.raised", "globe", "puzzlepiece.extension", "gearshape.2",
    ]

    var body: some View {
        ZStack(alignment: .topLeading) {
            menu.offset(x: 309)
            settings.offset(x: 309, y: 122.5)

            Path { path in
                for (y, end) in [(67.5, 335.0), (158.75, 447), (438.75, 352)] {
                    path.move(to: CGPoint(x: 246, y: y))
                    path.addLine(to: CGPoint(x: end, y: y))
                }
            }
            .stroke(ImportColor.accent, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1.5, 5.5]))

            callout(1, height: 42) { SafariExportWords.openSettings }.offset(y: 46.5)
            callout(2, height: 42) { SafariExportWords.clickPasswords }.offset(y: 137.75)
            callout(3, height: 58.5) {
                (Text("Click \(Image(systemName: "ellipsis.circle")) and select ")
                    + Text("Export All\nPasswords").fontWeight(.semibold))
                    .lineSpacing(1).fixedSize()
            }
            .offset(y: 409.5)
        }
        .frame(width: 754, height: 468, alignment: .topLeading)
        .contentShape(Rectangle())
        .accessibilityElement()
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel(
            "Safari’s menu with Settings chosen, and the Passwords pane of its Settings with Export All Passwords chosen"
        )
    }

    private func callout(_ number: Int, height: CGFloat, @ViewBuilder words: () -> some View) -> some View {
        SafariExportStep(number: number, size: 13.5, words: words)
            .padding(.leading, 14.5)
            .frame(width: 238, height: height, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(ImportColor.accent))
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 14) {
                Image(systemName: "apple.logo")
                Text("Safari").fontWeight(.bold)
                    .padding(.horizontal, 6).frame(height: 16)
                    .background(Self.faint, in: RoundedRectangle(cornerRadius: 4)).padding(.horizontal, -6)
                ForEach(["File", "Edit", "View", "History", "Bookmarks", "Window"], id: \.self) { Text($0) }
            }
            .padding(.leading, 14).frame(height: 22)
            VStack(alignment: .leading, spacing: 0) {
                menuRow("About Safari")
                menuRow("Safari Extensions…")
                menuRow("Settings…", key: "⌘ ,", isOn: true)
            }
            .padding(.horizontal, 4)
            .frame(width: 180, height: 60, alignment: .top)
            .background(ImportColor.sheet, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(ImportColor.cardBorder))
            .padding(.leading, 30)
        }
        .font(.system(size: 10.5)).foregroundStyle(ImportColor.cardText)
        .frame(width: 370, height: 80, alignment: .topLeading)
        .background(ImportColor.card)
        .clipShape(Self.panel)
        .overlay(Self.panel.strokeBorder(ImportColor.cardBorder))
    }

    private func menuRow(_ title: String, key: String = "", isOn: Bool = false) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(key)
        }
        .foregroundStyle(isOn ? .white : ImportColor.cardText)
        .padding(.horizontal, 8).frame(height: 17)
        .background(isOn ? ImportColor.accent : .clear, in: RoundedRectangle(cornerRadius: 4))
    }

    private var settings: some View {
        ZStack(alignment: .topLeading) {
            HStack(spacing: 5) {
                ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0.opacity(0.75)).frame(width: 7) }
            }
            .frame(height: 7).offset(x: 8, y: 6)
            Text("Passwords").font(.system(size: 9.5, weight: .semibold)).foregroundStyle(ImportColor.cardText)
                .frame(width: 427, height: 16).offset(y: 1)

            HStack(spacing: 0) {
                ForEach(Self.toolbar, id: \.self) { symbol in
                    let isOn = symbol == "key.fill"
                    VStack(spacing: 2) {
                        Image(systemName: symbol).font(.system(size: 11))
                            .foregroundStyle(isOn ? ImportColor.key : Self.faint).frame(height: 14)
                        if isOn {
                            Text("Passwords").font(.system(size: 7)).foregroundStyle(ImportColor.key)
                                .fixedSize().frame(height: 9)
                        } else {
                            Capsule().fill(Self.faint).frame(width: 22, height: 4).frame(height: 9)
                        }
                    }
                    .frame(width: 40, height: 31)
                    .background(isOn ? Self.faint : .clear, in: RoundedRectangle(cornerRadius: 5))
                }
            }
            .offset(x: 13.5, y: 17.25)
            ImportColor.cardBorder.frame(width: 427, height: 1).offset(y: 52)

            VStack(spacing: 0) {
                Capsule().strokeBorder(ImportColor.cardBorder).frame(height: 14).padding(6)
                ForEach([44, 56, 48, 52, 40] as [CGFloat], id: \.self) { width in
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 4).fill(Self.faint).frame(width: 18, height: 18)
                        VStack(alignment: .leading, spacing: 4) {
                            Capsule().fill(Self.faint).frame(width: width, height: 5)
                            Capsule().fill(Self.faint).frame(width: 34, height: 3)
                        }
                        Spacer()
                    }
                    .padding(.leading, 6).frame(height: 25)
                }
                Spacer(minLength: 0)
                Text("+   −   \(Image(systemName: "ellipsis.circle"))").font(.system(size: 10))
                    .foregroundStyle(ImportColor.cardText)
                    .padding(.leading, 6).frame(maxWidth: .infinity, minHeight: 16, alignment: .leading)
                    .overlay(alignment: .top) { ImportColor.cardBorder.frame(height: 1) }
            }
            .frame(width: 150, height: 216)
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(ImportColor.cardBorder))
            .offset(x: 10, y: 63)

            VStack(spacing: 5) {
                Capsule().fill(Self.faint).frame(width: 150, height: 4)
                Capsule().fill(Self.faint).frame(width: 96, height: 4)
            }
            .frame(width: 249, height: 216)
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(ImportColor.cardBorder))
            .offset(x: 168, y: 63)

            VStack(alignment: .leading, spacing: 0) {
                menuRow("Import Passwords…")
                menuRow("Export All Passwords…", isOn: true)
            }
            .font(.system(size: 9.5))
            .padding(2)
            .frame(width: 140)
            .background(ImportColor.sheet, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(ImportColor.cardBorder))
            .offset(x: 38, y: 279.25)
        }
        .frame(width: 427, height: 321, alignment: .topLeading)
        .background(ImportColor.sheet)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ImportColor.cardBorder))
        .frame(width: 445, height: 339)
        .background(ImportColor.card, in: Self.panel)
        .overlay(Self.panel.strokeBorder(ImportColor.cardBorder))
    }
}
