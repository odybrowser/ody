import Foundation
import OdyApplication

extension ImportedTab {
    var displayTitle: String {
        customTitle ?? TidyTitleConfiguration.tidyTitle(title.isEmpty ? nil : title, at: url)
            ?? (title.isEmpty ? url.host() ?? "Untitled" : title)
    }
}

extension ImportedNode {
    static func folderTitle(_ title: String) -> String { title.isEmpty ? "Untitled" : title }
}
