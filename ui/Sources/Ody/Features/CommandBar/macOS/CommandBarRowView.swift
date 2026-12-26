import AppKit
import ODK
import OdyApplication
import OdyDomain
import SwiftUI

struct CommandBarRowView: View {
    let row: CommandBar.Row
    let icon: String
    let favicon: NSImage?
    let selected: Bool
    let focus: Color
    var showsAddress = true
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isDark = colorScheme == .dark
        let faint = selected ? Color.white : CommandBarInk.color(isDark, 0.33, 0.33)
        let box = RoundedRectangle(cornerRadius: 6, style: .continuous)
        HStack(spacing: 9) {
            Group {
                if case .command(let command) = row.source {
                    if let extIcon = command.extensionIcon {
                        Image(nsImage: extIcon).resizable().scaledToFit()
                            .frame(width: 16, height: 16)
                            .frame(width: 24, height: 24)
                            .background(selected ? Color.white : .clear, in: box)
                    } else {
                        Image(systemName: command.icon)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(selected ? focus : CommandBarInk.color(isDark, 0.65, 0.78))
                            .frame(width: 24, height: 24)
                            .background(selected ? Color.white : CommandBarInk.color(isDark, 0.06, 0.1), in: box)
                    }
                } else if let favicon {
                    Image(nsImage: favicon).resizable().scaledToFit()
                        .frame(width: 16, height: 16)
                        .frame(width: 24, height: 24)
                        .background(selected ? Color.white : .clear, in: box)
                } else {
                    Image(systemName: icon)
                        .foregroundStyle(selected ? Color.white : CommandBarInk.color(isDark, 0.5, 0.66))
                        .frame(width: 24, height: 24)
                }
            }
            Text(row.title)
                .lineLimit(1)
            if case .command(let command) = row.source, let capsule = command.capsule {
                HStack(spacing: 4) {
                    if let icon = capsule.icon {
                        SpaceIconGlyph(icon: icon)
                            .font(.system(size: 11, weight: .medium))
                    }
                    Text(capsule.title)
                        .lineLimit(1)
                }
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 7)
                .frame(height: 22)
                .background(selected ? Color.white.opacity(0.2) : CommandBarInk.color(isDark, 0.07, 0.12), in: box)
            }
            if showsAddress, let address {
                Text("— " + address)
                    .lineLimit(1)
                    .foregroundStyle(faint)
            }
            Spacer(minLength: 0)
            if case .tab(let tab) = row.source {
                Text(tab.spaceName ?? (tab.isSplit ? "Switch to Split View" : "Switch to Tab"))
                    .foregroundStyle(faint)
                Image(systemName: "arrow.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(selected ? focus : CommandBarInk.color(isDark, 0.5, 0.66))
                    .frame(width: 24, height: 24)
                    .background(selected ? Color.white : CommandBarInk.color(isDark, 0.05, 0.05), in: box)
            } else if case .command(let command) = row.source, let shortcut = command.shortcut {
                Text(shortcut.symbols.joined())
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(selected ? Color.white : CommandBarInk.color(isDark, 0.55, 0.68))
                    .padding(.horizontal, 7)
                    .frame(height: 24)
                    .background(
                        selected ? Color.white.opacity(0.2) : CommandBarInk.color(isDark, 0.06, 0.1),
                        in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            }
        }
        .font(.system(size: 13, weight: .medium))
        .padding(.leading, 10)
        .padding(.trailing, 13)
        .frame(height: 46)
        .foregroundStyle(selected ? Color.white : CommandBarInk.color(isDark, 0.8, 0.8))
        .background(selected ? focus : .clear, in: RoundedRectangle(cornerRadius: 8))
        .frame(height: CommandBarView.rowHeight)
        .contentShape(Rectangle())
    }

    private var address: String? {
        if case .page(let page) = row.source { return page.isCurrent ? nil : ReadableAddress.text(page.url) }
        return row.isHistory || row.kind == .navSuggest ? row.url.map { ReadableAddress.text($0) } : nil
    }
}
