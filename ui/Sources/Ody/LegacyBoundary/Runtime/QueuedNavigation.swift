import Foundation

struct QueuedNavigation {
    enum Wait { case creation, handoff }

    let url: URL
    let wait: Wait
}
