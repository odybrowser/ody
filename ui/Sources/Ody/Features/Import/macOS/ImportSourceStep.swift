import AppKit
import ODK
import OdyApplication
import SwiftUI

struct ImportSourceStep: View {
    enum Choice { case arc, profile(ImportSourceProfile) }

    let sources: [ImportSource]
    let engine: any BrowserApplication
    let hasUnfinishedHistory: Bool
    let showUnfinishedHistory: () -> Void
    let dismiss: () -> Void
    let next: (Choice) -> Void

    private enum Card: Hashable { case arc, source(ImportSource) }
    @State private var card: Card?
    @State private var profiles: [ImportSourceProfile] = []
    @State private var profile: ImportSourceProfile?
    @State private var loading: Task<Void, Never>?
    @State private var isRunning: Bool?

    var body: some View {
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 16) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 62, height: 62)
                    .padding(.bottom, 1)
                Text("Import from your old browser").font(.system(size: 17, weight: .bold)).frame(height: 21)
                Group {
                    Text("Import everything you need from your old browser to hit the ground running with Ody.")
                    if let blurb { Text(blurb) }
                    if isRunning == true, case .source(let source) = card {
                        Text("Quit \(source.browser.name) to continue importing").foregroundStyle(ImportColor.quit)
                    }
                }
                .font(.system(size: 16)).lineSpacing(4).foregroundStyle(ImportColor.body)
                .frame(width: 258, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                if hasUnfinishedHistory {
                    Button("Retry unfinished history…", action: showUnfinishedHistory).buttonStyle(.link)
                }
            }
            .padding([.leading, .top], 28)

            ScrollView {
                VStack(spacing: 10) {
                    cardView(
                        .arc, name: "Arc",
                        app: NSWorkspace.shared.urlForApplication(withBundleIdentifier: ArcImport.bundleID))
                    ForEach(sources) { cardView(.source($0), name: $0.browser.name, app: $0.app) }
                }
                .frame(maxWidth: .infinity, minHeight: 230)
                .padding(.vertical, 17)
            }
            .frame(width: 258, height: 264)
            .offset(x: 294, y: 90)

            ImportCloseButton(action: dismiss).offset(x: 536, y: 28)

            HStack(spacing: 7) {
                ImportButton(title: "Maybe Later", primary: false, action: dismiss)
                ImportButton(title: "Next", isEnabled: choice != nil) { if let choice { next(choice) } }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .padding(28)
        }
        .frame(width: 580, height: 454)
        .background(ImportColor.sheet)
        .task(id: appToQuit) {
            guard let appToQuit else { return }
            for await running in WorkspaceClient.isApplicationRunning(appToQuit) { isRunning = running }
        }
    }

    private var appToQuit: String? {
        if case .source(let source) = card { source.browser.appToQuit } else { nil }
    }

    private var choice: Choice? {
        switch card {
        case .arc: .arc
        case .source: appToQuit == nil || isRunning == false ? profile.map(Choice.profile) : nil
        case nil: nil
        }
    }

    private var blurb: String? {
        switch card {
        case .arc: "We can import your Spaces, Favorites, tabs and history from Arc."
        case .source(let source):
            switch source.browser {
            case .safari: "We can import your history, passwords, and bookmarks from Safari."
            case .firefox: "We can import your history, autocomplete data, and bookmarks from Firefox."
            case .chrome, .edge, .brave, .dia: "We can import your history and bookmarks from \(source.browser.name)."
            }
        case nil: nil
        }
    }

    @ViewBuilder private func cardView(_ value: Card, name: String, app: URL?) -> some View {
        let isOn = card == value
        let icon = app.map { NSWorkspace.shared.icon(forFile: $0.path) }
        Button {
            select(value)
        } label: {
            HStack(spacing: 0) {
                ImportRadio(isOn: isOn).padding(.leading, 15)
                Text(name.uppercased()).font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(ImportColor.cardText).frame(maxWidth: .infinity)
                ZStack {
                    switch value {
                    case .source(let source) where source.browser == .dia: ImportColor.diaTile
                    case .source(let source) where source.browser == .firefox: ImportColor.firefoxTile
                    default: Color(nsColor: icon?.averageColor ?? .gray).opacity(0.55)
                    }
                    if let icon { Image(nsImage: icon).resizable().frame(width: 24, height: 24) }
                }
                .frame(width: 50)
            }
            .frame(width: 175, height: 48)
            .background(ImportColor.card)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(isOn ? ImportColor.accent : ImportColor.cardBorder, lineWidth: isOn ? 2 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .scaleEffect(isOn ? 1.04 : 1)
        .accessibilityLabel(name.uppercased())
        .accessibilityAddTraits(isOn ? .isSelected : [])
        if isOn, profiles.count > 1 {
            VStack(spacing: 0) {
                ForEach(Array(profiles.enumerated()), id: \.offset) { index, item in
                    if index > 0 { ImportColor.rule.frame(height: 1) }
                    Button {
                        profile = item
                    } label: {
                        HStack(spacing: 11) {
                            ImportCheck(isOn: profile == item)
                            Text(item.label)
                                .font(.system(size: 13, weight: .medium)).foregroundStyle(ImportColor.note)
                                .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 15).frame(height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(profile == item ? .isSelected : [])
                }
            }
            .frame(width: 152)
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(ImportColor.box))
        }
    }

    private func select(_ value: Card) {
        guard card != value else { return }
        card = value
        profiles = []
        profile = nil
        isRunning = nil
        loading?.cancel()
        guard case .source(let source) = value else { return }
        loading = Task {
            let found = await engine.importSourceProfiles(of: source)
            guard !Task.isCancelled else { return }
            profiles = found
            profile = found.first
        }
    }
}

extension NSImage {
    var averageColor: NSColor? {
        guard
            let pixel = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: 1, pixelsHigh: 1, bitsPerSample: 8, samplesPerPixel: 4,
                hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 4, bitsPerPixel: 32),
            let context = NSGraphicsContext(bitmapImageRep: pixel)
        else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        draw(in: NSRect(x: 0, y: 0, width: 1, height: 1))
        NSGraphicsContext.restoreGraphicsState()
        return pixel.colorAt(x: 0, y: 0)?.withAlphaComponent(1)
    }
}
