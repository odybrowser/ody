import AppKit
import OdyApplication
import OdyDomain
import SwiftUI

struct SpaceIconGlyph: View {
    let icon: String

    var body: some View {
        if icon.allSatisfy(\.isASCII) {
            Image(systemName: icon)
        } else {
            Text(icon)
        }
    }
}

struct SpaceIconPicker: View {
    let selection: String?
    let choose: (String?) -> Void
    @State private var category: Category

    private enum Category { case emoji, icon }

    init(selection: String?, choose: @escaping (String?) -> Void) {
        self.selection = selection
        self.choose = choose
        _category = State(initialValue: selection?.allSatisfy(\.isASCII) == false ? .emoji : .icon)
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Picker("Space icon type", selection: $category) {
                    Text("Emoji").tag(Category.emoji)
                    Text("Icon").tag(Category.icon)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Button {
                    choose(nil)
                } label: {
                    Image(systemName: "trash")
                }
                .disabled(selection == nil)
                .odyToolTip("Remove Space icon")
                .accessibilityLabel("Remove Space icon")
            }
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(28), spacing: 4), count: 7), spacing: 4) {
                ForEach(category == .icon ? Self.symbols : Self.emoji, id: \.self) { icon in
                    Button {
                        choose(icon)
                    } label: {
                        SpaceIconGlyph(icon: icon)
                            .font(.system(size: 16, weight: .medium))
                            .frame(width: 28, height: 28)
                            .background(
                                icon == selection ? Color.primary.opacity(0.13) : .clear,
                                in: RoundedRectangle(cornerRadius: 5)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        icon.replacingOccurrences(of: ".fill", with: "").replacingOccurrences(of: ".", with: " ")
                    )
                    .accessibilityAddTraits(icon == selection ? .isSelected : [])
                }
            }
        }
        .padding(12)
    }

    private static let symbols = [
        "star.fill", "heart.fill", "bolt.fill", "bookmark.fill", "flag.fill", "sparkles", "sun.max.fill",
        "moon.fill", "cloud.fill", "leaf.fill", "flame.fill", "drop.fill", "mountain.2.fill", "globe",
        "house.fill", "briefcase.fill", "folder.fill", "book.fill", "calendar", "tray.fill", "checkmark.circle.fill",
        "desktopcomputer", "terminal.fill", "hammer.fill", "gearshape.fill", "paintpalette.fill", "camera.fill",
        "headphones",
        "music.note", "film.fill", "gamecontroller.fill", "airplane", "bicycle", "cup.and.saucer.fill", "pawprint.fill",
    ]

    private static let emoji = [
        "😀", "😎", "🤓", "🥳", "🤖", "👋", "❤️",
        "⭐️", "✨", "⚡️", "🌈", "🔥", "☀️", "🌙",
        "🌱", "🌸", "🍀", "🐱", "🐶", "🦊", "🦋",
        "🏠", "🏙️", "🏕️", "🗺️", "✈️", "🚀", "🚲",
        "💼", "📚", "💻", "🎨", "🎮", "🎵", "☕️",
    ]
}
