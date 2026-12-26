import ODK
import OdyApplication
import OdyDomain
import SwiftUI

struct MediaControlsView: View {
    let media: PictureInPicture
    let isPrivate: Bool
    let theme: WindowTheme
    @State private var isExpanded = false
    @State private var volumeDrawerPageID: UUID?
    @State private var hover: Task<Void, Never>?

    private static let animation = Animation.spring(response: 0.25, dampingFraction: 0.9)
    private static let rowHeight: CGFloat = 33

    var body: some View {
        let controls = Array(media.visibleMediaControls(inPrivateWindow: isPrivate).reversed())
        let pages = controls.map(\.page)
        let heights = pages.map { page in
            Self.rowHeight * (!isExpanded ? 1 : volumeDrawerPageID == page.id ? 3 : 2)
        }
        let offsets = pages.indices.map { index in
            isExpanded ? heights[..<index].reduce(0) { $0 + $1 + 5 } : CGFloat(index) * 7
        }
        ZStack(alignment: .bottom) {
            ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
                MiniPlayerView(
                    pictureInPicture: media, theme: theme, page: page, type: controls[index].type,
                    isExpanded: isExpanded,
                    showsControls: isExpanded || index == 0,
                    showsVolume: Binding(
                        get: { volumeDrawerPageID == page.id },
                        set: { volumeDrawerPageID = $0 ? page.id : nil })
                )
                .frame(height: heights[index])
                .padding(.horizontal, isExpanded ? 0 : min(CGFloat(index) * 5, 45))
                .opacity(isExpanded ? 1 : max(1 - 0.2 * Double(index), 0.4))
                .offset(y: -offsets[index])
                .zIndex(Double(-index))
                .transition(.identity)
            }
        }
        .frame(height: pages.isEmpty ? 0 : (offsets.last ?? 0) + (heights.last ?? 0), alignment: .bottom)
        .padding(.horizontal, 8)
        .contentShape(Rectangle())
        .onHover { hovering in
            hover?.cancel()
            hover = Task {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { return }
                withAnimation(Self.animation) {
                    isExpanded = hovering
                    if !hovering { volumeDrawerPageID = nil }
                }
            }
        }
        .onChange(of: pages.isEmpty) { if pages.isEmpty { isExpanded = false } }
        .animation(Self.animation, value: volumeDrawerPageID)
    }
}

private struct MiniPlayerView: View {
    let pictureInPicture: PictureInPicture
    let theme: WindowTheme
    let page: any Page
    let type: MediaControlsType
    let isExpanded: Bool
    let showsControls: Bool
    @Binding var showsVolume: Bool
    @Environment(\.windowColorScheme) private var scheme

    var body: some View {
        let palette = theme.semanticColorPalette[scheme]
        let state = page.mediaSession.state
        let isPlaying = state?.status == .active
        let ink: Color = scheme == .dark ? .white : .black
        HStack(spacing: 0) {
            MusicalIcon(
                animating: type == .audioVideo && isPlaying && !isExpanded && shouldAnimateMusicalIcon(page.url)
            ) {
                Button {
                    pictureInPicture.showTab(of: page.id)
                } label: {
                    favicon.modifier(MiniPlayerHoverFill())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back to Tab")
            }
            Spacer(minLength: 0)
            switch type {
            case .audioVideo:
                MiniPlayerButton(
                    symbol: "backward.end.fill", label: "Previous Track", isEnabled: state?.hasPreviousTrack == true,
                    showsToolTip: false
                ) { page.mediaSession.playPreviousTrack() }
                Spacer(minLength: 0)
                MiniPlayerButton(
                    symbol: isPlaying ? "pause.fill" : "play.fill", label: isPlaying ? "Pause" : "Play",
                    isEnabled: state != nil && state?.status != .inactive
                ) { isPlaying ? page.mediaSession.pause() : page.mediaSession.play() }
                Spacer(minLength: 0)
                MiniPlayerButton(
                    symbol: "forward.end.fill", label: "Next Track", isEnabled: state?.hasNextTrack == true,
                    showsToolTip: false
                ) { page.mediaSession.playNextTrack() }
                Spacer(minLength: 0)
                MiniPlayerButton(
                    symbol: volumeSymbol(state), label: page.isMuted ? "Unmute" : "Adjust Tab Volume",
                    isSelected: showsVolume
                ) {
                    if page.isMuted { pictureInPicture.toggleMuted(page.id) } else { showsVolume.toggle() }
                }
            case .recording:
                let canToggleMicrophone = state?.canToggleMicrophone == true
                let canToggleCamera = state?.canToggleCamera == true
                MiniPlayerButton(
                    symbol: canToggleMicrophone && state?.isMicrophoneOn != true ? "mic.slash.fill" : "mic.fill",
                    label: "Toggle Microphone", font: .system(size: 14), isEnabled: canToggleMicrophone
                ) { page.mediaSession.toggleMicrophone() }
                MiniPlayerButton(
                    symbol: canToggleCamera && state?.isCameraOn != true ? "video.slash.fill" : "video.fill",
                    label: "Toggle Camera", font: .system(size: 14), isEnabled: canToggleCamera
                ) { page.mediaSession.toggleCamera() }
                .padding(.leading, 4)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 33)
        .opacity(showsControls ? 1 : 0)
        .offset(y: showsVolume ? -33 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .overlay(alignment: .bottom) {
            VolumeSlider(
                value: state?.volume ?? 1, fill: palette.maxContrastColor.color, track: ink.opacity(0.1)
            ) { page.mediaSession.setVolume($0) }
            .padding(.horizontal, 8)
            .frame(height: 33)
            .opacity(showsVolume ? 1 : 0)
            .allowsHitTesting(showsVolume)
        }
        .overlay(alignment: .top) {
            HStack(spacing: 0) {
                let title = Text(page.title)
                    .font(.system(size: 13))
                    .foregroundStyle(ink.opacity(scheme == .dark ? 0.66 : 0.5))
                if MediaControlsFlags.miniPlayerMarqueeTitleEnabled {
                    MarqueeText(text: title, isActive: isExpanded)
                } else {
                    title.lineLimit(1)
                }
                Spacer(minLength: 8)
                if pictureInPicture.canOpenPictureInPicture(for: page) {
                    MiniPlayerButton(symbol: "rectangle.on.rectangle", label: "Open Picture in Picture") {
                        pictureInPicture.openPictureInPicture(for: page)
                    }
                }
                MiniPlayerButton(symbol: "xmark", label: "Close Mini Player") {
                    pictureInPicture.closeMediaControls(for: page.id)
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, 10)
            .frame(height: 33)
            .opacity(isExpanded ? 1 : 0)
            .allowsHitTesting(isExpanded)
        }
        .background(palette.backgroundExtra.color, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.white.opacity(scheme == .dark ? 0.1 : 0), lineWidth: 0.5)
        }
        .onTapGesture { pictureInPicture.showTab(of: page.id) }
        .environment(\.miniPlayerInk, ink)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Mini Player")
    }

    @ViewBuilder private var favicon: some View {
        if let icon = page.favicon {
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .frame(width: 16, height: 16)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        } else {
            RoundedRectangle(cornerRadius: 4)
                .fill((scheme == .dark ? Color.white : .black).opacity(0.28))
                .frame(width: 16, height: 16)
        }
    }

    private func shouldAnimateMusicalIcon(_ url: URL?) -> Bool {
        guard let host = url?.host()?.lowercased() else { return false }
        return [
            "bandcamp.com", "music.apple.com", "music.youtube.com", "nts.live", "pandora.com", "soundcloud.com",
            "spotify.com", "tidal.com",
        ].contains { host == $0 || host.hasSuffix(".\($0)") }
    }

    private func volumeSymbol(_ state: MediaSessionState?) -> String {
        if page.isMuted { return "speaker.slash.fill" }
        guard let state, !state.isMuted else { return "speaker.fill" }
        return "speaker.wave.\(min(3, Int(state.volume * 3) + 1)).fill"
    }
}

extension EnvironmentValues {
    @Entry fileprivate var miniPlayerInk = Color.white
}

private struct MiniPlayerButton: View {
    let symbol: String
    let label: String
    var font = Font.system(size: 12, weight: .bold)
    var isEnabled = true
    var isSelected = false
    var showsToolTip = true
    let action: () -> Void
    @Environment(\.miniPlayerInk) private var ink
    @Environment(\.windowColorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(font)
                .foregroundStyle(ink.opacity((scheme == .dark ? 0.66 : 0.5) * (isEnabled ? 1 : 1 / 3)))
                .modifier(MiniPlayerHoverFill(isSelected: isSelected, isEnabled: isEnabled))
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(label)
        .odyToolTip(showsToolTip && isEnabled ? .init(title: label) : nil)
    }
}

private struct MiniPlayerHoverFill: ViewModifier {
    var isSelected = false
    var isEnabled = true
    @State private var isHovered = false
    @Environment(\.miniPlayerInk) private var ink

    func body(content: Self.Content) -> some View {
        content
            .frame(width: 24, height: 24)
            .background(ink.opacity(isSelected || (isHovered && isEnabled) ? 0.08 : 0), in: .rect(cornerRadius: 6))
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
    }
}

private struct VolumeSlider: View {
    let value: Double
    let fill: Color
    let track: Color
    let set: (Double) -> Void

    var body: some View {
        GeometryReader { geometry in
            let thumbWidth: CGFloat = 18
            let travel = geometry.size.width - thumbWidth
            let x = travel * min(1, max(0, value))
            ZStack(alignment: .leading) {
                Capsule().fill(track).frame(height: 5)
                Capsule().fill(fill).frame(width: x + thumbWidth / 2, height: 5)
                Capsule().fill(Color(white: 0.85)).frame(width: thumbWidth, height: 14).offset(x: x)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged {
                    let volume = min(1, max(0, ($0.location.x - thumbWidth / 2) / travel))
                    set((volume * 10).rounded() / 10)
                })
        }
        .accessibilityElement()
        .accessibilityLabel("Volume")
        .accessibilityValue("\(Int(value * 100)) %")
    }
}
