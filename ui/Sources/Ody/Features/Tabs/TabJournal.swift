import OdyDomain
import OdyIdentity

@MainActor
package protocol TabJournal: AnyObject {
    func rejection(ofCommitIn context: ContextID) -> EditRejection?
    func committed(_ change: TabStoreChange)
    func refused(_ edits: [TabEdit], with rejection: EditRejection)
}
