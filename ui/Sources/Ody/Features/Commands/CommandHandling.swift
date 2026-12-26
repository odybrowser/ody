import OdyApplication

@MainActor
package protocol CommandHandling<Command>: AnyObject {
    associatedtype Command
    func state(of command: Command) -> CommandState
    func perform(_ command: Command)
}
