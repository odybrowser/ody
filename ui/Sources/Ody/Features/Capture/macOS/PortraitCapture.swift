import AppKit
import ODK
import SwiftUI
import UniformTypeIdentifiers

enum PortraitBackground: String {
    case website, wallpaper, custom
}

struct PortraitSettings: DynamicProperty {
    @AppStorage("portraitCaptureBackground") var background = PortraitBackground.custom
    @AppStorage("portraitCaptureColorPercentage") var hue = 0.59
    @AppStorage("portraitCaptureHidesWatermark") var hidesWatermark = false

    static let stops: [Color] = [.pink.opacity(0.3), .pink, .red, .orange, .yellow, .green, .cyan, .blue, .indigo]
    var sliderPosition: Double {
        get { min(1, ((hue + 0.13).truncatingRemainder(dividingBy: 1)) / 0.82) }
        nonmutating set {
            hue = (0.87 + min(1, max(0, newValue)) * 0.82).truncatingRemainder(dividingBy: 1)
            background = .custom
        }
    }
}

@MainActor
struct PortraitCapture {
    static let previewSize = CGSize(width: 240, height: 128)
    let image: CGImage
    let websiteColor: NSColor
    let wallpaper: NSImage?
    let host: String?

    init?(snapshot: NSImage?, page: any Page, colors: TopBarColorClient) {
        guard let image = snapshot?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        self.image = image
        websiteColor =
            colors.appliedColor(for: page)
            ?? NSBitmapImageRep(cgImage: image).colorAt(x: image.width - 1, y: min(1, image.height - 1))
            ?? colors.startingColor(for: page)
        wallpaper = page.view.window?.screen.flatMap(NSWorkspace.shared.desktopImageURL(for:)).flatMap(
            NSImage.init(contentsOf:))
        host = page.url?.host()
    }

    func artwork(width: CGFloat, settings: PortraitSettings, preview: Bool = false) -> some View {
        let height = width * Self.previewSize.height / Self.previewSize.width
        let inset = height * 0.10
        return ZStack(alignment: .bottomLeading) {
            Color(nsColor: websiteColor)
            if settings.background == .wallpaper, let wallpaper {
                Image(nsImage: wallpaper).resizable().scaledToFill().frame(width: width, height: height).clipped()
            } else if settings.background == .custom {
                LinearGradient(
                    colors: [
                        Color(
                            hue: (settings.hue + 0.94).truncatingRemainder(dividingBy: 1), saturation: 0.40,
                            brightness: 0.94),
                        Color(hue: settings.hue, saturation: 0.50, brightness: 0.76),
                    ], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            Image(decorative: image, scale: 1)
                .resizable().scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: width * 0.008))
                .padding(width * 0.01)
                .background(.white.opacity(0.55), in: RoundedRectangle(cornerRadius: width * 0.018))
                .shadow(color: .black.opacity(0.25), radius: width * 0.02, y: width * 0.008)
                .padding(inset)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !preview && !settings.hidesWatermark {
                Text("Ody")
                    .font(.system(size: inset * 0.40, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, inset * 0.24)
                    .background(.black.opacity(0.55), in: Capsule())
                    .padding(.leading, inset * 0.3)
                    .padding(.bottom, inset * 0.18)
            }
        }
        .frame(width: width, height: height)
    }

    func png() -> Data? {
        let aspect = Self.previewSize.width / Self.previewSize.height
        let width = max(CGFloat(image.width) / (0.98 - 0.2 / aspect), CGFloat(image.height) / (0.8 / aspect - 0.02))
        let renderer = ImageRenderer(
            content: artwork(width: width, settings: PortraitSettings()))
        return renderer.cgImage.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
    }
}

extension PortraitCapture {
    func save(in window: NSWindow) {
        guard let png = png() else {
            window.presentError(CocoaError(.fileWriteUnknown))
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = (host ?? "Portrait Capture") + ".png"
        panel.beginSheetModal(for: window) { response in
            guard response == .OK, let file = panel.url else { return }
            do { try png.write(to: file, options: .atomic) } catch { window.presentError(error) }
        }
    }
}
