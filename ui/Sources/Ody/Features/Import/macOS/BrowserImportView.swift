import ODK
import OdyApplication
import SwiftUI
import UniformTypeIdentifiers

struct BrowserImportView: View {
    let imports: ImportController
    let engine: any BrowserApplication
    let window: UUID
    let currentSpace: () -> UUID?
    let dismiss: () -> Void
    let succeed: () -> Void
    let relaunch: () -> Void
    let open: (UUID) -> Void

    enum Step {
        case browser, fullDiskAccess(ImportSourceProfile), other(ImportSourceProfile), unfinished, source, spaces,
            review, done(ArcImportResult)
    }
    @State var step = Step.browser
    @State var sources: [ImportSource]?
    @State var plan = BrowserImport()
    @State var choosingFile = false
    @State var markdown = false
    @State var progress: String?
    @State var error: String?

    var existing: [ImportDestination] { imports.destinations }
    var imported: Set<String> { imports.importedSpaces }

    var body: some View {
        Group {
            switch step {
            case .browser: browser
            case .fullDiskAccess(let profile):
                FullDiskAccessView(dismiss: dismiss, next: { step = .other(profile) }, restart: relaunch)
            case .other(let profile):
                SourceImportView(
                    source: profile, imports: imports, engine: engine, window: window, currentSpace: currentSpace,
                    dismiss: dismiss,
                    succeed: succeed, open: open, progress: $progress)
            default:
                VStack(alignment: .leading, spacing: 18) {
                    switch step {
                    case .unfinished: unfinished
                    case .source: source
                    case .spaces: spaces
                    case .review: review
                    case .done(let result): done(result)
                    case .browser, .fullDiskAccess, .other: EmptyView()
                    }
                    if let error {
                        Text(error).foregroundStyle(DialogColor.error).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(32)
                .frame(width: 560, alignment: .leading)
            }
        }
        .foregroundStyle(DialogColor.title)
        .tint(DialogColor.primary)
        .disabled(progress != nil)
        .overlay {
            if let progress {
                VStack(spacing: 12) {
                    ProgressView()
                    Text(progress).font(.headline)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DialogColor.sheet.opacity(0.96))
            }
        }
        .fileImporter(
            isPresented: $choosingFile, allowedContentTypes: [.json, UTType(filenameExtension: "md") ?? .plainText]
        ) { response in
            switch response {
            case .success(let url): load(url)
            case .failure(let failure): error = failure.localizedDescription
            }
        }
    }

    func commit(retrying previous: ArcImportResult? = nil) {
        guard progress == nil else { return }
        progress = previous == nil ? "Importing your sidebar…" : "Importing browsing history…"
        error = nil
        Task {
            defer { progress = nil }
            do {
                let result: ArcImportResult
                if let previous {
                    result = previous
                } else {
                    result = try await imports.apply(plan, in: window)
                }
                if !result.history.isEmpty { progress = "Importing browsing history…" }
                step = .done(await imports.importHistory(of: result))
            } catch { self.error = error.localizedDescription }
        }
    }

    @ViewBuilder func done(_ result: ArcImportResult) -> some View {
        DialogIcon(systemName: result.history.isEmpty ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
        if result.firstSpace != nil {
            DialogText(
                title: "Your sidebar is ready",
                message:
                    "\(summary) imported. You can restore your previous sidebar from Help → Restore Data. Created Profiles will remain in Ody."
            )
        } else {
            DialogText(title: "Browsing history", message: "Your Spaces and Favorites haven’t changed.")
        }
        if result.addedHistory { Text("Browsing history imported.") }
        if !result.history.isEmpty {
            Text(
                "Ody couldn’t import all history for \(result.history.map(\.name).joined(separator: ", ")). Quit the browser it came from and check that the original Profiles are available."
            )
            .foregroundStyle(DialogColor.error).fixedSize(horizontal: false, vertical: true)
            Button("Retry History") { commit(retrying: result) }
            Text("To retry later, choose Ody → Import from Another Browser…").foregroundStyle(DialogColor.body)
        }
        HStack {
            DialogButtonView(title: "Done", kind: .cancel, action: dismiss)
            Spacer()
            if let firstSpace = result.firstSpace {
                DialogButtonView(title: "Open First Space", kind: .primary) {
                    dismiss(); open(firstSpace)
                }
            }
        }
    }
}

struct ImportTree: View {
    let items: [ImportedNode]

    var body: some View {
        ForEach(items) { item in
            switch item.kind {
            case .tab(let tab):
                Label(tab.displayTitle, systemImage: "globe").lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading).help(tab.url.absoluteString)
            case .folder(let title, _):
                DisclosureGroup(ImportedNode.folderTitle(title)) { ImportTree(items: item.children) }
            case .split(let split):
                DisclosureGroup(split.title ?? "Split View") { ImportTree(items: item.children) }
            }
        }
        .font(.callout)
        .foregroundStyle(DialogColor.body)
    }
}
