import OdyDomain
import OdyIdentity

package typealias Revision = UInt64

package struct TabStoreChange: Equatable, Sendable {
    package let context: ContextID
    package let revision: Revision
    package let changes: RecordChanges
    package let inverse: [TabEdit]?
}
