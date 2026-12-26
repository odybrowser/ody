import AppKit
import OdyApplication
import SwiftUI

struct PlaceholderView: View {
    static let snapshotOpacity = 0.57

    let image: NSImage

    var body: some View {
        Color.clear
            .overlay(alignment: .top) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .opacity(Self.snapshotOpacity)
            }
            .clipped()
    }
}

struct ReadinessCover: View {
    let readiness: PageReadiness?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if readiness?.coversPage == true {
            (colorScheme == .dark ? Color.black : .white).allowsHitTesting(false)
        }
    }
}
