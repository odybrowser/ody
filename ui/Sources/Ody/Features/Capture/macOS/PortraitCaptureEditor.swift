import AppKit
import SwiftUI

struct PortraitCaptureEditor: View {
    let capture: PortraitCapture
    let copy: () -> Void
    let save: () -> Void
    private var settings = PortraitSettings()

    var body: some View {
        VStack(spacing: 8) {
            Button(action: copy) {
                Text("Capture in Portrait Mode").font(.system(size: 13, weight: .semibold))
                    .frame(maxWidth: .infinity).frame(height: 32)
                    .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                    .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.primary.opacity(0.12)) }
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
            ZStack(alignment: .bottomLeading) {
                capture.artwork(width: PortraitCapture.previewSize.width, settings: settings, preview: true)
                Button {
                    settings.hidesWatermark.toggle()
                } label: {
                    Text("Ody").font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(settings.hidesWatermark ? 0.35 : 0.7))
                        .frame(width: 32, height: 32)
                        .background(.black.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .odyToolTip(settings.hidesWatermark ? "Show watermark" : "Hide watermark")
                .accessibilityLabel("Watermark")
                .accessibilityValue(settings.hidesWatermark ? "Off" : "On")
                .padding(4)
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .contextMenu { Button("Save PNG…", action: save) }
            HStack(spacing: 12) {
                swatch("Use Website Color", selected: settings.background == .website) {
                    settings.background = .website
                } label: {
                    Color(nsColor: capture.websiteColor)
                }
                GeometryReader { geometry in
                    let travel = max(1, geometry.size.width - 20)
                    ZStack(alignment: .leading) {
                        Capsule().fill(
                            LinearGradient(colors: PortraitSettings.stops, startPoint: .leading, endPoint: .trailing)
                        )
                        .frame(height: 12)
                        Circle().fill(.white).shadow(radius: 1)
                            .frame(width: 20, height: 20)
                            .offset(x: travel * settings.sliderPosition)
                    }
                    .frame(maxHeight: .infinity).contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0).onChanged { value in
                            settings.sliderPosition = (value.location.x - 10) / travel
                        }
                    )
                    .accessibilityRepresentation {
                        Slider(
                            value: Binding(
                                get: { settings.sliderPosition }, set: { settings.sliderPosition = $0 }), in: 0...1
                        ) { Text("Background color") }
                    }
                }
                swatch("Use Desktop Wallpaper", selected: settings.background == .wallpaper && capture.wallpaper != nil)
                {
                    settings.background = .wallpaper
                } label: {
                    if let wallpaper = capture.wallpaper {
                        Image(nsImage: wallpaper).resizable().scaledToFill()
                    } else {
                        Image(systemName: "desktopcomputer")
                    }
                }
                .disabled(capture.wallpaper == nil)
            }
            .padding(.horizontal, 4)
            .frame(height: 24)
        }
        .padding(10).frame(width: 260)
    }

    private func swatch(
        _ title: String, selected: Bool, action: @escaping () -> Void, @ViewBuilder label: () -> some View
    ) -> some View {
        Button(action: action) {
            label().frame(width: 16, height: 16).clipShape(Circle())
                .overlay { if selected { Circle().strokeBorder(.white, lineWidth: 2) } }
        }
        .buttonStyle(.plain).accessibilityLabel(title).odyToolTip(title)
    }
}
