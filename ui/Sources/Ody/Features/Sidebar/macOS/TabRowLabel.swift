import OdyApplication
import SwiftUI

struct TabRowLabel<Rename: View>: View {
    let row: TabRowState
    let chrome: any SidebarRowChrome
    let showsSavedTitle: Bool
    let isRenaming: Bool
    let toggleMute: () -> Void
    @ViewBuilder let rename: () -> Rename
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if row.isRecording { RecordingDot().padding(.trailing, 2) }
        chrome.favicon(of: row.content)
            .frame(width: 24, height: 24)
        if row.isAudible {
            TabMuteButton(isMuted: row.isMuted, toggle: toggleMute).padding(.leading, 4)
        }
        Group {
            if isRenaming {
                rename()
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    Text(showsSavedTitle ? row.savedTitle : row.title)
                    if !showsSavedTitle, let subtitle = row.subtitle {
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(theme.addressText)
                            .transition(.opacity.combined(with: .offset(y: -2)))
                    }
                }
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxHeight: .infinity)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: showsSavedTitle ? nil : row.subtitle)
            }
        }
        .font(.system(size: 14))
        .foregroundStyle(theme.foreground)
        .padding(.leading, row.isAudible ? 2 : 6)
        Spacer(minLength: 0)
    }
}
