import Foundation

@MainActor
package protocol UndoRegistering: AnyObject {
    func register(_ name: String, id: UUID, _ action: @escaping @MainActor () -> Void)
    func keep(_ name: String, id: UUID, _ action: @escaping @MainActor () -> Void)
    func remove(id: UUID)
    func removeAll()
    func grouped(_ body: () -> Void)
}
