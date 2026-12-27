import OdyIdentity

package protocol ContextStorage: Sendable {
    var context: ContextID { get }
    func write(_ batch: ContextBatch) throws
}

package protocol ApplicationStorage: Sendable {
    func write(_ batch: ApplicationBatch) throws
}
