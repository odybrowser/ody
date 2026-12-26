import SwiftUI

struct LegacyUnreadBadge: View {
    let model: WindowModel
    let tab: UUID
    let isShown: Bool

    var body: some View {
        let gmail = isShown ? model.features.previews.gmailInbox(for: tab) : nil
        Color.clear
            .overlay(alignment: .bottomTrailing) {
                if gmail?.hasUnread(since: model.state.tree.tab(tab)?.viewedAt) == true {
                    Circle().fill(Color(red: 0.918, green: 0.263, blue: 0.208))
                        .frame(width: 7, height: 7)
                        .padding(6)
                        .accessibilityLabel("Unread Gmail")
                }
            }
            .task(id: gmail.map(ObjectIdentifier.init)) {
                guard let gmail else { return }
                while !Task.isCancelled {
                    await model.features.previews.refreshGmail(gmail, from: tab)
                    try? await Task.sleep(for: .seconds(60))
                }
            }
            .allowsHitTesting(false)
    }
}
