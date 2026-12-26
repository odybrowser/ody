import ODK
import OdyApplication
import SwiftUI
import UniformTypeIdentifiers

extension BrowserImportView {
    @ViewBuilder var browser: some View {
        if let sources {
            ImportSourceStep(
                sources: sources, engine: engine, hasUnfinishedHistory: !imports.history.pending.isEmpty,
                showUnfinishedHistory: { step = .unfinished }, dismiss: dismiss
            ) { choice in
                error = nil
                switch choice {
                case .arc: step = .source
                case .profile(let profile):
                    step =
                        profile.browser == .safari && !FullDiskAccessAuthorizer.isAuthorized
                        ? .fullDiskAccess(profile) : .other(profile)
                }
            }
        } else {
            ProgressView().frame(width: 580, height: 454)
                .task {
                    let found = await engine.availableImportSources()
                        .sorted { $0.browser.rawValue < $1.browser.rawValue }
                    sources = found
                    if found.isEmpty { step = .source }
                }
        }
    }

    @ViewBuilder var unfinished: some View {
        pendingHistory
        HStack {
            DialogButtonView(title: "Back", kind: .cancel) {
                error = nil; step = .browser
            }
            Spacer()
        }
    }

    @ViewBuilder var pendingHistory: some View {
        let pending = imports.history.pending
        if !pending.isEmpty {
            let destinations = existing
            VStack(alignment: .leading, spacing: 8) {
                Text("Unfinished history import").font(.headline)
                Text("Retry history without adding Spaces or Favorites again.")
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(pending) { job in
                            let destination = destinations.first { $0.id == job.destination }
                            let mapping = "\(job.name) → \(destination?.name ?? "Unavailable Profile")"
                            Text(mapping).lineLimit(1).help(mapping)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.frame(height: min(80, CGFloat(pending.count) * 21))
                HStack {
                    Button("Retry History") { commit(retrying: .init(history: pending)) }
                    Button("Remove from List") {
                        do {
                            try imports.history.remove(pending)
                            error = nil
                        } catch { self.error = "Ody couldn’t clear the pending history import." }
                    }.help("Forget these retries and keep everything already imported.")
                }
            }
        }
    }

    @ViewBuilder var source: some View {
        if sources?.isEmpty != false, !imports.history.pending.isEmpty {
            pendingHistory
            Divider()
        }
        HStack(spacing: 10) {
            if let arc = NSWorkspace.shared.urlForApplication(withBundleIdentifier: ArcImport.bundleID) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: arc.path)).resizable().frame(width: 56, height: 56)
            } else {
                DialogIcon(systemName: "sidebar.left")
            }
            Image(systemName: "arrow.right").font(.title2).foregroundStyle(DialogColor.note)
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 56, height: 56)
        }
        DialogText(
            title: "Bring your Arc sidebar to Ody",
            message:
                "Keep your Spaces, Favorites, folders and tabs together. You’ll get to review everything before Ody adds it."
        )
        VStack(alignment: .leading, spacing: 6) {
            if ArcImport.isAvailable {
                Label("Arc found on this Mac", systemImage: "checkmark.circle.fill")
                    .font(.headline).foregroundStyle(DialogColor.primary)
                Text("Continue with your local sidebar or choose a saved copy.")
            } else {
                Text("Choose StorableSidebar.json, a dated Arc sidebar backup, or Arc Data Export.md.")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(DialogColor.picker, in: RoundedRectangle(cornerRadius: 12))
        Text(
            "Ody leaves Arc unchanged. Local profiles can include browsing history. Passwords, extensions and sign-ins stay in Arc."
        )
        .foregroundStyle(DialogColor.body).fixedSize(horizontal: false, vertical: true)
        HStack {
            if sources?.isEmpty == false {
                DialogButtonView(title: "Back", kind: .cancel) {
                    error = nil; step = .browser
                }
            } else {
                DialogButtonView(title: "Maybe Later", kind: .cancel, action: dismiss)
            }
            Spacer()
            if ArcImport.isAvailable {
                DialogButtonView(title: "Choose File…", kind: .auxiliary) { choosingFile = true }
                DialogButtonView(title: "Continue", kind: .primary) { load(ArcImport.sidebar) }
            } else {
                DialogButtonView(title: "Choose File…", kind: .primary) { choosingFile = true }
            }
        }
    }

    func load(_ url: URL) {
        guard progress == nil else { return }
        error = nil
        progress = "Reading your sidebar…"
        Task {
            defer { progress = nil }
            do {
                var result = try await ArcImport.read(url)
                result.prepare(existing: existing, imported: imported)
                plan = result
                markdown = url.pathExtension.lowercased() == "md"
                step = .spaces
            } catch { self.error = error.localizedDescription }
        }
    }
}
