import OdyAnalytics
import SwiftUI

struct AnalyticsPreferences: View {
    let analytics: AnalyticsClient
    let openInfo: (URL) -> Void

    static let info = URL(string: "https://odybrowser.github.io/ody/features/usage-data/")!

    private var explanation: String {
        switch analytics.availability {
        case .unconfigured: "This build of Ody sends no usage data."
        case .doNotTrack: "DO_NOT_TRACK is set, so this copy of Ody sends no usage data."
        case .available:
            """
            Minimal sends Ody’s developers a few counts through Cloudflare and PostHog: that Ody was installed or \
            updated, the days it was used, roughly how many Spaces it has and which features were used that day. \
            They carry a random ID made for this copy of Ody. Ody never sends the sites you visit, what you type \
            or anything on a page. Off stops this at once and deletes the ID and anything not yet sent from this \
            Mac. What was already sent is not deleted.
            """
        }
    }

    var body: some View {
        Text("Usage Data").font(.system(size: 11)).foregroundStyle(.secondary).padding(.leading, 10)
            .padding(.top, 4)
        PreferencesPaneSection {
            PreferenceRow {
                Text("Share usage data")
            } control: {
                Picker(
                    "Share usage data",
                    selection: Binding {
                        analytics.isMeasuring ? AnalyticsSetting.minimal : .off
                    } set: {
                        analytics.choose($0)
                    }
                ) {
                    Text("Minimal").tag(AnalyticsSetting.minimal)
                    Text("Off").tag(AnalyticsSetting.off)
                }
                .preferencePopup()
                .disabled(analytics.availability != .available)
            }
        }
        VStack(alignment: .leading, spacing: 4) {
            Text(explanation).fixedSize(horizontal: false, vertical: true)
            Button("What Ody collects…") { openInfo(Self.info) }.buttonStyle(.link)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
    }
}
