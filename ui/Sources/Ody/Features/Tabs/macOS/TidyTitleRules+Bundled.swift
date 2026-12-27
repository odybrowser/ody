import Foundation
import OdyApplication

extension TidyTitleRules {
    static let bundled = TidyTitleRules(
        data: Bundle.module.url(forResource: "web_content_behavior", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) })
}
