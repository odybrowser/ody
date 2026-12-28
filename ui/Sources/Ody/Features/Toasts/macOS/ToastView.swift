import AppKit
import OdyApplication
import OdyDomain
import SwiftUI

struct ToastView: View {
    let toast: Toast
    let background: WindowTheme.Background
    let onAccessoryTap: () -> Void
    var onSave: (URL) -> Void = { _ in }
    @State private var showsAccessory = false
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let base = background.toastBaseColor
        let isLight = base.hslLightness >= 0.45
        let foreground = isLight ? Color.black : .white
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        content(foreground)
            .fixedSize()
            .padding(.vertical, 10)
            .frame(minHeight: 42)
            .background {
                fill(base, in: shape)
                LinearGradient(
                    colors: isLight
                        ? [.white.opacity(0.4), .white.opacity(0.2)] : [.black.opacity(0.2), .black.opacity(0.4)],
                    startPoint: .top, endPoint: .bottom
                )
                .clipShape(shape)
            }
            .overlay(shape.strokeBorder(.black.opacity(0.3), lineWidth: 1 / displayScale))
            .background {
                shape.padding(1)
                    .shadow(color: .black.opacity(0.2), radius: 16, y: 6)
                    .mask {
                        Rectangle().padding(-60).overlay { shape.blendMode(.destinationOut) }.compositingGroup()
                    }
            }
            .overlay(alignment: .bottomTrailing) {
                if case .webContentConsumedHotkey = toast.message {
                    Button(action: onAccessoryTap) {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text("Edit the shortcut")
                            Image(systemName: "arrow.up.right")
                        }
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(foreground)
                        .fixedSize()
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background { fill(base, in: RoundedRectangle(cornerRadius: 12)) }
                    }
                    .buttonStyle(.plain)
                    .opacity(showsAccessory ? 1 : 0)
                    .alignmentGuide(.bottom) { $0[.top] }
                    .padding(.trailing, 13)
                    .task {
                        try? await Task.sleep(for: .seconds(0.5))
                        withAnimation(Self.animation) { showsAccessory = true }
                    }
                }
            }
            .foregroundStyle(foreground)
    }

    @ViewBuilder
    private func content(_ foreground: Color) -> some View {
        switch toast.message {
        case .webContentConsumedHotkey(_, let keys, let title):
            HStack(spacing: 7.5) {
                keyCap(keys, foreground, padding: 7.25)
                label("again to \(title)")
            }
            .padding(.leading, 11)
            .padding(.trailing, 11.5)
        case .undo(let text):
            HStack(spacing: 6) {
                label("\(text)! Use")
                keyCap("⌘Z", foreground, padding: 8)
                label("to undo.")
            }
            .padding(.horizontal, 12)
        case .copiedInfo:
            label("Copied \(Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody") Info!")
                .padding(.horizontal, 12)
        case .copiedQuote:
            HStack(spacing: 8) {
                Image(systemName: "quote.bubble.fill").font(.system(size: 13))
                VStack(alignment: .leading, spacing: 1) {
                    label("Copied Link")
                    Text("With Quote").font(.system(size: 11, weight: .medium)).opacity(0.5)
                }
            }
            .padding(.horizontal, 12)
        case .screenshotCopied(let file): screenshot("Screenshot Copied to Clipboard", file, foreground)
        case .screenshotCopyFailed(let file): screenshot("Couldn’t Copy Screenshot", file, foreground)
        case .screenshotSaveFailed(let file, let reason):
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    label("Couldn’t Save Screenshot")
                    Text(reason).font(.system(size: 11, weight: .medium)).opacity(0.5).lineLimit(2)
                        .frame(maxWidth: 300, alignment: .leading)
                }
                Button {
                    onSave(file)
                } label: {
                    keyCap("Retry", foreground, padding: 8)
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, 12)
            .padding(.trailing, 8)
        case .importSucceeded:
            label(toast.message.text ?? "").padding(.horizontal, 13)
        default:
            label(toast.message.text ?? "").padding(.horizontal, 12)
        }
    }

    private func screenshot(_ text: String, _ file: URL, _ foreground: Color) -> some View {
        HStack(spacing: 8) {
            label(text)
            Button {
                onSave(file)
            } label: {
                keyCap("Save", foreground, padding: 8)
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.system(size: 14, weight: .medium))
    }

    private func keyCap(_ keys: String, _ foreground: Color, padding: CGFloat) -> some View {
        Text(keys)
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, padding)
            .frame(minHeight: 27)
            .background(foreground.opacity(0.1), in: RoundedRectangle(cornerRadius: 6))
    }

    static let animation = Animation.spring(response: 0.4, dampingFraction: 0.7, blendDuration: 0.1)

    private func fill(_ base: NSColor, in shape: RoundedRectangle) -> some View {
        ZStack {
            WindowMaterial(
                material: NSVisualEffectView.Material(rawValue: 1)!, blendingMode: .withinWindow, state: .active)
            Color(nsColor: base).opacity(0.8)
        }
        .clipShape(shape)
    }
}

extension WindowTheme.Background {
    var toastBaseColor: NSColor {
        let colors: [ThemeColor] =
            switch style {
            case .color(.blendedGradient(let gradient)): gradient.baseColors
            case .color(.blendedSingleColor(let single)): [single.color]
            case .color(.basicColor(let basic)): [basic.color]
            }
        let components = colors.compactMap { color -> [CGFloat]? in
            let color = NSColor(
                colorSpace: .extendedSRGB,
                components: [color.red, color.green, color.blue, 1].map { CGFloat($0) }, count: 4
            ).usingColorSpace(.displayP3)
            return color.map { [$0.redComponent, $0.greenComponent, $0.blueComponent] }
        }
        guard !components.isEmpty else { return .white }
        let mean = (0..<3).map { index in components.reduce(0) { $0 + $1[index] } / CGFloat(components.count) }
        return NSColor(displayP3Red: mean[0], green: mean[1], blue: mean[2], alpha: 1)
    }
}

extension NSColor {
    fileprivate var hslLightness: CGFloat {
        let components = [redComponent, greenComponent, blueComponent]
        return (components.max()! + components.min()!) / 2
    }
}
