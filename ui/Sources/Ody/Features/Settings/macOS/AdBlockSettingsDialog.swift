import OdyAdBlocker
import SwiftUI

struct AdBlockSettingsDialog: View {
    let adBlocker: AdBlocker
    let openInfo: (URL) -> Void
    let used: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Advanced Ad Block Settings").font(.system(size: 18, weight: .semibold))
                Text("Block common components found across the web by using additional rules and filters.")
                    .font(.system(size: 14))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, 12)
            ScrollView(.vertical) {
                VStack(spacing: 16) {
                    ForEach(BlockListCategory.allCases, id: \.self, content: section)
                }
            }
            .frame(height: 342)
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .toggleStyle(.checkbox)
        .padding(24)
        .frame(width: 422)
    }

    private func section(_ category: BlockListCategory) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(category.title).font(.system(size: 14, weight: .semibold))
            VStack(alignment: .leading, spacing: 8) {
                ForEach(BlockListCatalogue.feeds.filter { $0.category == category }, content: row)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ feed: BlockListFeed) -> some View {
        HStack {
            Toggle(
                isOn: Binding {
                    adBlocker.selectedLists.contains(feed.id)
                } set: {
                    adBlocker.setList(feed.id, enabled: $0)
                    used()
                }
            ) {
                Text(feed.displayName).font(.system(size: 13))
            }
            Spacer()
            Button {
                openInfo(feed.infoURL)
            } label: {
                Image(systemName: "info.circle").font(.system(size: 13)).foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .padding(.trailing, 20)
            .accessibilityLabel("About \(feed.displayName)")
        }
    }
}

extension BlockListCategory {
    fileprivate var title: String {
        switch self {
        case .generic: "Ad Blockers"
        case .privacy: "Trackers"
        case .cookies: "Cookie Banners"
        case .regional: "Regional Ad Blockers"
        }
    }
}
