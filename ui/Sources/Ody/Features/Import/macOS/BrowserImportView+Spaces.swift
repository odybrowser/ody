import ODK
import OdyApplication
import SwiftUI
import UniformTypeIdentifiers

extension BrowserImportView {
    @ViewBuilder var spaces: some View {
        HStack {
            Text("Choose your Spaces").font(.title2.bold())
            Spacer()
            Button(plan.selected.count == plan.spaces.count ? "Deselect All" : "Select All") {
                plan.selected = plan.selected.count == plan.spaces.count ? [] : Set(plan.spaces.map(\.id))
            }
            .buttonStyle(.link)
        }
        Text(
            markdown
                ? "This export contains links only. Each Space starts with a separate Profile and folders are flattened."
                : "Spaces in the same Profile share Favorites and sign-ins. Expand a Space to preview its tabs."
        )
        .foregroundStyle(DialogColor.body).fixedSize(horizontal: false, vertical: true)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(plan.profiles) { profile in
                    VStack(alignment: .leading, spacing: 9) {
                        Label(profile.name, systemImage: "person.crop.circle").font(.headline)
                        if plan.includeFavorites, !profile.favorites.isEmpty {
                            DisclosureGroup("Favorites") { ImportTree(items: profile.favorites) }.padding(.leading, 22)
                        }
                        ForEach(plan.spaces.filter { $0.profile == profile.id }) { space in
                            spaceRow(space)
                        }
                    }
                }
            }
            .padding(14)
        }
        .frame(height: 240)
        .background(DialogColor.field, in: RoundedRectangle(cornerRadius: 10))
        HStack(spacing: 22) {
            if plan.profiles.contains(where: { !$0.favorites.isEmpty }) {
                Toggle("Favorites", isOn: $plan.includeFavorites)
            }
            if plan.spaces.contains(where: { !$0.unpinned.isEmpty }) {
                Toggle("Unpinned tabs", isOn: $plan.includeUnpinned)
            }
            if plan.profiles.contains(where: { $0.history != nil }) {
                Toggle("Browsing history", isOn: $plan.includeHistory)
            }
        }
        if plan.includeHistory, plan.selectedProfiles.contains(where: { $0.history != nil }) {
            Text(
                "Ody adds up to 90 days of history for the entire Profile, including unselected Spaces. Importing a Profile’s history again adds its visits a second time. Restoring the sidebar won’t undo it."
            )
            .font(.callout).foregroundStyle(DialogColor.body).fixedSize(horizontal: false, vertical: true)
        }
        HStack {
            DialogButtonView(title: "Back", kind: .cancel) { step = .source }
            Spacer()
            Text(summary).foregroundStyle(DialogColor.body)
            DialogButtonView(title: "Next", kind: .primary, isEnabled: !plan.selected.isEmpty) { step = .review }
        }
    }

    func spaceRow(_ space: BrowserImport.Space) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Toggle(
                space.name,
                isOn: Binding(
                    get: { plan.selected.contains(space.id) },
                    set: { selected in
                        if selected { plan.selected.insert(space.id) } else { plan.selected.remove(space.id) }
                    })
            ).labelsHidden()
            DisclosureGroup {
                ImportTree(items: space.pinned)
                if plan.includeUnpinned, !space.unpinned.isEmpty {
                    Text("Unpinned tabs").font(.caption).foregroundStyle(DialogColor.note)
                    ImportTree(items: space.unpinned)
                }
            } label: {
                HStack {
                    SpaceIconGlyph(icon: space.icon ?? "square.stack.3d.up.fill")
                        .frame(width: 24, height: 24)
                        .background(
                            (space.theme ?? .default).primaryColorPalette.midTone.color.opacity(0.38),
                            in: RoundedRectangle(cornerRadius: 6))
                    Text(space.name).lineLimit(1)
                    Spacer()
                    if imported.contains(space.id) {
                        Text("Already imported").font(.caption).foregroundStyle(DialogColor.body)
                    }
                }
            }
        }
    }

    var summary: String {
        let count = plan.selected.count
        let tabs = plan.tabCount
        return "\(count) \(count == 1 ? "Space" : "Spaces") · \(tabs) \(tabs == 1 ? "tab" : "tabs")"
    }

    @ViewBuilder var review: some View {
        DialogText(
            title: "Review your import",
            message: "Choose where each Profile goes. Ody adds new Spaces and keeps your existing tabs and Favorites.")
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ForEach($plan.profiles) { $profile in
                    let spaces = plan.selectedSpaces.filter { $0.profile == profile.id }
                    if !spaces.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(profile.name).font(.headline).lineLimit(1)
                                Spacer()
                                Picker("Destination", selection: $profile.destination) {
                                    Text("New Profile").tag(nil as UUID?)
                                    ForEach(existing) { Text($0.name).tag(Optional($0.id)) }
                                }.labelsHidden().frame(width: 205)
                            }
                            Text(spaces.map(\.name).joined(separator: ", ")).foregroundStyle(DialogColor.body)
                            if plan.includeHistory, profile.history != nil {
                                Label("Includes browsing history for this Profile", systemImage: "clock")
                                    .font(.callout).foregroundStyle(DialogColor.body)
                            }
                            if profile.destination == nil {
                                DialogTextField(placeholder: "New Profile name", text: $profile.newName)
                            }
                        }
                    }
                }
            }.padding(2)
        }.frame(height: 190)
        VStack(alignment: .leading, spacing: 6) {
            Text(summary).font(.headline)
            Text("You’ll need to sign in again in new Profiles.")
            if plan.hasLiveFolders { Text("Live Folders will become regular folders.") }
            if plan.skipped > 0 {
                Text(
                    "The source contains \(plan.skipped) unsupported \(plan.skipped == 1 ? "item" : "items"). Ody will skip them."
                )
            }
            if !plan.selected.isDisjoint(with: imported) {
                Text("Importing again creates duplicate Spaces and can duplicate Favorites.").foregroundStyle(.orange)
            }
            if let problem = plan.problem(existing: existing) { Text(problem).foregroundStyle(DialogColor.error) }
        }
        .foregroundStyle(DialogColor.body)
        HStack {
            DialogButtonView(title: "Back", kind: .cancel) {
                error = nil; step = .spaces
            }
            Spacer()
            DialogButtonView(title: "Import", kind: .primary, isEnabled: plan.problem(existing: existing) == nil) {
                commit()
            }
        }
    }
}
