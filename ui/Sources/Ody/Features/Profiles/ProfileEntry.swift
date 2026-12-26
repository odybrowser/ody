import OdyApplication
import OdyDomain

package struct ProfileEntry: Identifiable, Hashable, Sendable {
    package let id: ProfileID
    package var name: String

    package init(id: ProfileID, name: String) {
        self.id = id
        self.name = name
    }
}

@MainActor
package protocol ProfileQueries: AnyObject {
    var profiles: [ProfileEntry] { get }
    func name(of profile: ProfileID) -> String
}
