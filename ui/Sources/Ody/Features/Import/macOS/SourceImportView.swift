import AppKit
import ODK
import OdyApplication
import SwiftUI

struct SourceImportView: View {
    let source: ImportSourceProfile
    let imports: ImportController
    let engine: any BrowserApplication
    let window: UUID
    let currentSpace: () -> UUID?
    let dismiss: () -> Void
    let succeed: () -> Void
    let open: (UUID) -> Void
    @Binding var progress: String?

    private enum Step { case destination, bookmarks, failed, passwords }
    @State private var step = Step.destination
    @State private var plan: SourceImport
    @State private var hasChosen = false
    @State private var result: SourceImport.Result?
    @State private var chosen: Set<UUID> = []
    @State private var error: String?
    @FocusState private var isNaming: Bool

    init(
        source: ImportSourceProfile, imports: ImportController, engine: any BrowserApplication, window: UUID,
        currentSpace: @escaping () -> UUID?, dismiss: @escaping () -> Void, succeed: @escaping () -> Void,
        open: @escaping (UUID) -> Void, progress: Binding<String?>
    ) {
        self.source = source
        self.imports = imports
        self.engine = engine
        self.window = window
        self.currentSpace = currentSpace
        self.dismiss = dismiss
        self.succeed = succeed
        self.open = open
        _progress = progress
        _plan = State(initialValue: SourceImport(source: source))
    }

    private var existing: [ImportDestination] { imports.destinations }
    private var name: String { source.browser.name }

    var body: some View {
        switch step {
        case .destination: destination
        case .bookmarks: bookmarks
        case .failed: failed
        case .passwords: passwords
        }
    }

    private func end() {
        if source.browser == .safari { step = .passwords } else { dismiss() }
    }

    @ViewBuilder private var passwords: some View {
        if let result {
            SafariPasswordsView(
                importPasswords: { await imports.importPasswords(from: $0, for: result) },
                dismiss: dismiss, done: result.failed.isEmpty ? succeed : dismiss)
        }
    }

    private var destination: some View {
        let rows = min(existing.count, 6)
        let isNew = hasChosen && plan.destination == nil
        let problem = hasChosen ? plan.problem(existing: existing) : nil
        return ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Which Ody Profile should we import to?").font(.system(size: 17, weight: .bold))
                    .frame(height: 21)
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(existing) { profile in
                            radioRow(profile.name, isOn: hasChosen && plan.destination == profile.id) {
                                hasChosen = true
                                plan.destination = profile.id
                            }
                            .frame(height: 46)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .frame(width: 524, height: CGFloat(rows) * 46 + 8)
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(ImportColor.box))
                .padding(.top, 24)

                HStack(spacing: 0) {
                    radioRow(isNew ? "New Profile:" : "Create a New Profile", isOn: isNew) {
                        hasChosen = true
                        plan.destination = nil
                        isNaming = true
                    }
                    .fixedSize()
                    if isNew {
                        TextField("Personal", text: $plan.newName)
                            .textFieldStyle(.plain).font(.system(size: 14)).focused($isNaming)
                            .padding(.horizontal, 12).frame(height: 48)
                            .background(ImportColor.nameField, in: RoundedRectangle(cornerRadius: 10))
                            .padding(.leading, 1).padding(.trailing, 31)
                    }
                    Spacer(minLength: 0)
                }
                .frame(width: 524, height: 79)
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(ImportColor.box))
                .padding(.top, 8)

                HStack {
                    Group {
                        if let error {
                            Text(error).foregroundStyle(DialogColor.error)
                        } else if isNew, !plan.trimmedName.isEmpty {
                            if let problem {
                                Text(problem).foregroundStyle(DialogColor.error)
                            } else {
                                Text(
                                    "This will create a new Space and assign your **\(plan.trimmedName)** Profile to it."
                                )
                                .foregroundStyle(ImportColor.note)
                            }
                        }
                    }
                    .font(.system(size: 13.5)).lineLimit(2)
                    Spacer()
                    ImportButton(title: "Import", isEnabled: hasChosen && problem == nil) { start() }
                }
                .frame(width: 524, height: 37)
                .padding(.top, 24)
            }
            .padding(.leading, 28).padding(.top, 61)

            ImportCloseButton(action: dismiss).offset(x: 536, y: 28)
        }
        .frame(width: 580, height: 289 + CGFloat(rows) * 46, alignment: .topLeading)
        .background(ImportColor.sheet)
    }

    private func radioRow(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 24) {
                ImportRadio(isOn: isOn)
                Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(ImportColor.note)
                Spacer(minLength: 0)
            }
            .padding(.leading, 17).frame(maxHeight: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func start() {
        guard progress == nil else { return }
        progress = "Now importing… Sit tight!"
        error = nil
        Task {
            defer { progress = nil }
            do {
                let result = try await imports.apply(plan, in: window, currentSpace: currentSpace(), show: open)
                self.result = result
                if !result.bookmarks.isEmpty || result.unreadable.contains(.bookmarks) {
                    step = .bookmarks
                } else if result.status == .allSucceeded {
                    end()
                } else {
                    step = .failed
                }
            } catch { self.error = error.localizedDescription }
        }
    }

    @ViewBuilder private var bookmarks: some View {
        if let result {
            let all = Set(result.bookmarks.flatMap(\.ids))
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Bookmarks get an upgrade.").font(.system(size: 17, weight: .bold)).frame(height: 21)
                    Text(
                        "Choose which bookmarks to bring along. We say, keep the ones you visit every day and let go of the rest."
                    )
                    .font(.system(size: 16)).lineSpacing(4).foregroundStyle(ImportColor.body)
                    .frame(width: 367, height: 65, alignment: .topLeading)
                    ScrollView {
                        VStack(spacing: 0) {
                            if !all.isEmpty || source.browser != .firefox {
                                BookmarkRow(
                                    title: "Select All", isOn: !all.isEmpty && chosen == all, isSelectAll: true,
                                    hasRule: !all.isEmpty
                                ) {
                                    chosen = chosen == all ? [] : all
                                }
                            }
                            BookmarkRows(items: result.bookmarks, depth: 0, chosen: $chosen)
                        }
                        .padding(.vertical, 10)
                    }
                    .frame(width: 384, height: 364)
                    .background(.white, in: RoundedRectangle(cornerRadius: 10))
                }
                .padding(.leading, 28).padding(.top, 61)

                ImportCloseButton(action: dismiss).offset(x: 396, y: 28)

                HStack(spacing: 7) {
                    if let error {
                        Text(error).font(.system(size: 13)).foregroundStyle(DialogColor.error).lineLimit(2)
                        Spacer(minLength: 8)
                    }
                    ImportButton(title: "Maybe Later", primary: false) { finish(result, pinning: []) }
                    ImportButton(title: "Next", isEnabled: !chosen.isEmpty) { finish(result, pinning: chosen) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(28)
            }
            .frame(width: 440, height: 635)
            .background(ImportColor.sheet)
        }
    }

    private func finish(_ result: SourceImport.Result, pinning chosen: Set<UUID>) {
        guard progress == nil else { return }
        progress = "Now importing… Sit tight!"
        error = nil
        Task {
            defer { progress = nil }
            guard await imports.pin(chosen, of: result) else {
                error = "That Profile has no Space left. Add one, then choose Next again."
                return
            }
            if result.status == .allSucceeded { end() } else { step = .failed }
        }
    }

    private func retry(_ previous: SourceImport.Result) {
        guard progress == nil else { return }
        progress = "Now importing… Sit tight!"
        Task {
            defer { progress = nil }
            let result = await imports.retry(previous)
            self.result = result
            if previous.failed.contains(.bookmarks), !result.failed.contains(.bookmarks), !result.bookmarks.isEmpty {
                chosen = []
                step = .bookmarks
            } else if result.status == .allSucceeded {
                end()
            }
        }
    }

    @ViewBuilder private var failed: some View {
        if let result {
            VStack(alignment: .leading, spacing: 18) {
                DialogIcon(systemName: "exclamationmark.triangle.fill")
                DialogText(
                    title: result.status == .allFailed
                        ? "We weren’t able to import your data. Please try again!"
                        : "Only some of your data imported. Please try again!",
                    message:
                        "Check that the \(name) Profile is still on this Mac. Try Again brings only what didn’t come over."
                )
                HStack(spacing: 7) {
                    Spacer()
                    ImportButton(title: "Done", primary: false, action: end)
                    ImportButton(title: "Try Again") { retry(result) }
                }
            }
            .padding(28)
            .frame(width: 440, alignment: .leading)
        }
    }
}
