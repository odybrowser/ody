import Foundation
import OdyIdentity

@MainActor
package protocol AutoArchiveHost: AnyObject {
    var presented: Set<ContentID> { get }
    func isLive(_ content: ContentID, in context: ContextID) -> Bool
    func close(_ contents: [ContentID], in context: ContextID, finish: @escaping @MainActor (ClosingResult) -> Void)
    func archiveLittleWindows(where isIdle: ([LittleIdleTab]) -> Bool)
}
